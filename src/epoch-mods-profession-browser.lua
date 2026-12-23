-- Crafting and trainer search, recipe pricing and discovery, and inventory snapshots.
do
local E=EpochModsStormscion
local P=E.Interface and E.Interface.Professions
if not P then return end
local B={}
P.Browser=B
local configs={
 craft={frame='TradeSkillFrame',scroll='TradeSkillListScrollFrame',count='GetNumTradeSkills',
  info='GetTradeSkillInfo',expand='ExpandTradeSkillSubClass',collapse='CollapseTradeSkillSubClass',
  update='TradeSkillFrame_Update',select='TradeSkillFrame_SetSelection',setting='professionSearch'},
 trainer={frame='ClassTrainerFrame',scroll='ClassTrainerListScrollFrame',count='GetNumTrainerServices',
  info='GetTrainerServiceInfo',expand='ExpandTrainerSkillLine',collapse='CollapseTrainerSkillLine',
  update='ClassTrainerFrame_Update',select='ClassTrainer_SetSelection',setting='trainerSearch'},
}
local keys={[129]=3273,[164]=2018,[165]=2108,[171]=2259,[185]=2550,[186]=2656,
 [197]=3908,[202]=4036,[333]=7411,[755]=25229,[773]=45357}
local categories={[0]='Enchantments',[1]='Consumables',[3]='Weapons',[4]='Gems',[5]='Armor',[8]='Trade goods',[16]='Other'}
local trainerSeen={}
local unpack=unpack
local inventory={}

local scheduleRefresh,updateExpandedRows

local function enabled(state)
 return E.ModuleEnabled('interface')and E.Settings('interface')[state.setting]~=false
end
local function catalogueEnabled()
 return E.ModuleEnabled('interface')and E.Settings('interface').professionRecipes~=false
end
local function pricingEnabled()
 return E.ModuleEnabled('interface')and E.Settings('interface').professionPricing~=false
  and (not E.FeatureSettings or E.FeatureSettings.CanOwnFeature('professionsClaimed'))
  and not (IsAddOnLoaded and IsAddOnLoaded('ElvUI'))
end

local function skillKey(name)
 if not name then return end
 if name==GetSpellInfo(2575)then return 186 end -- Mining on the Skills tab.
 for key,spell in pairs(keys)do if GetSpellInfo(spell)==name then return key end end
end

local retryAfter,loadReason
local function data()
 if E.ProfessionRecipes then return E.ProfessionRecipes end
 local now=GetTime and GetTime()
 if now and retryAfter and now<retryAfter then return nil,loadReason end
 if LoadAddOn and not InCombatLockdown()then
  local _,failure=LoadAddOn('StormUIProfessionData')
  loadReason=failure
  retryAfter=now and now+15
 end
 return E.ProfessionRecipes,loadReason
end

local function allHeaders(state,fn)
 for i=_G[state.count](),1,-1 do
  local name,second,third,fourth=_G[state.info](i)
  local kind=state==configs.craft and second or third
  if kind=='header'then
   fn(i,name,fourth==true or fourth==1)
  end
 end
end

local function openHeaders(state)
 local restore={}
 allHeaders(state,function(index,name,expanded)
  if not expanded then restore[name]=true;_G[state.expand](index)end
 end)
 return restore
end

local function closeHeaders(state,names)
 if not names then return end
 allHeaders(state,function(index,name,expanded)
  if expanded and names[name]then _G[state.collapse](index)end
 end)
end

local function queryMatches(query,...)
 local label=table.concat({...},' '):lower()
 for word in query:gmatch('%S+')do if not label:find(word,1,true)then return false end end
 return true
end

local function newSearch(frame,placeholder,onQuery)
 local box=E.UISearch.NativeInput(frame,113,100)
 E.UISearch.Attach(box,{native=true,placeholder=placeholder,onChange=function(value)
  onQuery(value:lower():match('^%s*(.-)%s*$'))
 end})
 return box
end

local hoveredRecipe,tipWatcher
local function clearTip(button)
 if hoveredRecipe==button then
  hoveredRecipe=nil
  if tipWatcher then tipWatcher:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
 end
 if not GameTooltip.GetOwner or GameTooltip:GetOwner()==button then GameTooltip:Hide()end
end

local function makeList(parent,priceColumns,catalogue)
 local recipeList=priceColumns or catalogue
 local ROW=recipeList and 16 or 18
 local list=CreateFrame('Frame',nil,parent)
 list.priceColumns=priceColumns
 list:EnableMouse(true);list:EnableMouseWheel(true);list.rows={};list.entries={};list.offset=0
 local background=list:CreateTexture(nil,'BACKGROUND')
 if catalogue then
  E.CPA.SetPanelAppearance(list,'inset')
  background:SetPoint('TOPLEFT',3,-3);background:SetPoint('BOTTOMRIGHT',-3,3)
 else background:SetAllPoints(list)end
 if priceColumns then
  local lining=list:CreateTexture(nil,'BACKGROUND',nil,-1)
  lining:SetAllPoints(list);lining:SetTexture(.045,.035,.025,1)
 end
 if recipeList then background:SetTexture([[Interface\DialogFrame\UI-DialogBox-Background-Dark]])
 else background:SetTexture(.047,.039,.029,1)end
 local empty=list:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
 empty:SetPoint('TOPLEFT',6,-8);empty:SetPoint('TOPRIGHT',-6,-8)
 empty:SetJustifyH('CENTER');empty:SetText('No matches')
 local scroll=CreateFrame('Slider',nil,list)
 local scrollbarX=priceColumns and 19 or -3
 local arrowInset=catalogue and 3 or 1
 scroll:SetPoint('TOPRIGHT',scrollbarX,-16-arrowInset);scroll:SetPoint('BOTTOMRIGHT',scrollbarX,16+arrowInset);scroll:SetWidth(16)
 scroll:SetOrientation('VERTICAL');scroll:SetValueStep(1);scroll:EnableMouse(true);scroll:EnableMouseWheel(true)
 scroll:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
 scroll:SetBackdropColor(.09,.08,.06,1)
 scroll:SetThumbTexture([[Interface\Buttons\UI-ScrollBar-Knob]])
 local thumb=scroll:GetThumbTexture()
 thumb:SetSize(16,21)
 local function arrow(direction,edge,offset,step)
  local b=CreateFrame('Button',nil,list);b:SetSize(16,16)
  b:SetPoint(edge,list,edge,scrollbarX,offset)
  local path=[[Interface\Buttons\UI-ScrollBar-Scroll]]..direction..'Button-'
  b:SetNormalTexture(path..'Up');b:SetPushedTexture(path..'Down')
  b:SetDisabledTexture(path..'Disabled')
  b:SetScript('OnClick',function()scroll:SetValue(scroll:GetValue()+step)end)
  return b
 end
 local up=arrow('Up','TOPRIGHT',-arrowInset,-1)
 local down=arrow('Down','BOTTOMRIGHT',arrowInset,1)
 local maximum=0
 function list:Render()
  local visible=math.max(1,math.floor((self:GetHeight()-3)/ROW))
  for i=1,visible do
   local row=self.rows[i]
   if not row then
    row=CreateFrame('Button',nil,self);self.rows[i]=row
    row:SetHeight(ROW);row:SetPoint('TOPLEFT',5,-(i-1)*ROW-2)
    row:SetPoint('TOPRIGHT',priceColumns and -4 or -23,-(i-1)*ROW-2)
    row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
    row.left=row:CreateFontString(nil,'ARTWORK',recipeList and 'GameFontHighlight'or 'GameFontHighlightSmall')
    if priceColumns then
     row.toggle=row:CreateTexture(nil,'ARTWORK');row.toggle:SetSize(14,14);row.toggle:SetPoint('LEFT',0,0)
    end
    row.left:SetPoint('LEFT',4,0);row.left:SetJustifyH('LEFT');row.left:SetWordWrap(false)
    row.right=row:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall')
    row.right:SetPoint('RIGHT',-3,0);row.right:SetJustifyH('RIGHT')
    row.left:SetPoint('RIGHT',row.right,'LEFT',-6,0)
    if self.priceColumns then
     row.available=row:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall')
     row.available:SetPoint('LEFT',row,'LEFT',0,0)
     row.right:SetWidth(63);row.right:SetWordWrap(false)
     row.cost=row:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall')
     row.cost:SetPoint('RIGHT',row.right,'LEFT',-3,0)
     row.cost:SetWidth(63);row.cost:SetWordWrap(false);row.cost:SetJustifyH('RIGHT')
    end
    row:SetScript('OnClick',function(button)if button.entry and button.entry.click then button.entry.click(button.entry)end end)
    row:SetScript('OnEnter',function(button)if button.entry and button.entry.tip then button.entry.tip(button,button.entry)end end)
    row:SetScript('OnLeave',clearTip)
   end
   local entry=self.entries[self.offset+i]
   local changed=row.entry~=entry or row.result~=(entry and entry.result)
   row.entry=entry
   row.result=entry and entry.result
   if self.PaintSource then self:PaintSource(row,entry)end
   if entry then
    row.left:SetText(entry.label);row.right:SetText(entry.detail or'')
    if entry.markColor then row.right:SetTextColor(unpack(entry.markColor))end
    if row.cost then
     row.cost:SetText(entry.costLabel or'')
     if entry.header then
      row.toggle:SetTexture(entry.expanded and [[Interface\Buttons\UI-MinusButton-Up]] or [[Interface\Buttons\UI-PlusButton-Up]])
      row.toggle:Show()
     else row.toggle:Hide()end
     -- Keep craftable counts in the indent, out of the clipped name column.
     -- Read visible rows even when a bag change reused the recipe cache.
     local count=not entry.header and tonumber((select(3,GetTradeSkillInfo(entry.index))))
     local available=count and count>0 and ('['..count..']')or ''
     row.available:SetText(available)
     if available~=''then row.available:SetTextColor(unpack(entry.color))end
     local indent=available~=''and math.max(24,math.ceil(row.available:GetStringWidth())+4)or 24
     row.left:ClearAllPoints();row.left:SetPoint('LEFT',entry.header and 16 or indent,0)
     if entry.costLabel and entry.costLabel~=''then row.left:SetPoint('RIGHT',row.cost,'LEFT',-4,0)
     elseif entry.detail and entry.detail~=''then row.left:SetPoint('RIGHT',row.right,'LEFT',-4,0)
     else row.left:SetPoint('RIGHT',row,'RIGHT',-3,0)end
    end
    if entry.selected then row:LockHighlight()else row:UnlockHighlight()end
    if entry.selected then row.left:SetTextColor(1,1,1)else row.left:SetTextColor(unpack(entry.color))end;row:Show()
   else row:Hide()end
   if changed and hoveredRecipe==row then
    if entry and entry.tip then entry.tip(row,entry)else clearTip(row)end
   end
  end
  for i=visible+1,#self.rows do self.rows[i]:Hide()end
  if #self.entries==0 then empty:Show()else empty:Hide()end
  if self.offset==0 then up:Disable()else up:Enable()end
  if self.offset>=maximum then down:Disable()else down:Enable()end
 end
 function list:Refresh(entries,emptyMessage)
  self.entries=entries
  empty:SetText(emptyMessage or'No matches')
  local visible=math.max(1,math.floor((self:GetHeight()-3)/ROW))
  maximum=math.max(0,#entries-visible)
  scroll:SetMinMaxValues(0,maximum)
  self.offset=math.min(self.offset,maximum)
  scroll:SetValue(self.offset)
  if maximum>0 then scroll:Show();up:Show();down:Show()
  else scroll:Hide();up:Hide();down:Hide()end
  list:Render()
 end
 scroll:SetScript('OnValueChanged',function(_,value)list.offset=math.floor(value+.5);list:Render()end)
 local function wheel(_,delta)scroll:SetValue(scroll:GetValue()-delta*3)end
 list:SetScript('OnMouseWheel',wheel);scroll:SetScript('OnMouseWheel',wheel)
 list:SetScript('OnHide',function()if hoveredRecipe and hoveredRecipe:GetParent()==list then clearTip(hoveredRecipe)end end)
 function list:ResetScroll()scroll:SetValue(0)end
 list:Hide()
 return list
end

local gold={1,.82,.25}
local canLearn={.45,1,.48}
local locked={.65,.65,.65}
local ordinary={1,1,1}
local trainerColors={available=canLearn,unavailable={1,.44,.35},used=locked}
local function selectedLink(index)
 local link=GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(index)
 return link and tonumber(link:match(':(%d+)'))
end
local function selection(state)
 local craft=state==configs.craft
 local root=_G[state.frame]
 local index=craft and root.selectedSkill or root.selectedService
 if not index or index<1 then return end
 local name,sub,kind=_G[state.info](index)
 if not name or (craft and sub or kind)=='header'then return end
 return name,not craft and sub or nil,craft and selectedLink(index)
end

local function restoreSelection(state,name,rank,spell)
 if not name then return end
 local craft=state==configs.craft
 for index=1,_G[state.count]()do
  local label,sub,kind=_G[state.info](index)
  if label==name and (craft and sub or kind)~='header'
   and (craft and (not spell or selectedLink(index)==spell)or not craft and sub==rank)then
   _G[state.select](index)
   return
  end
 end
 local root=_G[state.frame]
 if craft then
  root.selectedSkill=nil
  TradeSkillCreateButton:Disable();if TradeSkillCreateAllButton then TradeSkillCreateAllButton:Disable()end
 else
  root.selectedService=nil
  _G[state.select](nil);ClassTrainerTrainButton:Disable()
 end
end

local priceAge=24*60*60
local bindScanner,bindCache
-- Maximum base yields for the variable recipes in the Reborn Spell.dbc
-- snapshot. The companion catalogue supplies the corresponding minimums.
local trainerMaximumYield={
 [3931]=3,[3937]=4,[3941]=3,[3946]=5,[3950]=4,[3962]=4,[8339]=3,[23787]=3,
}
local function itemRef(link,id,name)
 id=id or type(link)=='string' and tonumber(link:match('item:(%d+)'))
 return {id=id or nil,link=id and link or nil,name=name}
end
local function itemKey(item)
 local prices=E.MarketPrices
 if prices and prices.Key then return prices.Key(item)end
 return item.id or item.link or item.name and item.name:lower()
end
local function mergeMaterial(materials,byItem,item,quantity,have)
 local key=itemKey(item)
 local existing=key and byItem[key]
 if not existing then
  item.quantity,item.have=quantity,have
  materials[#materials+1]=item
  if key then byItem[key]=item end
 else
  existing.quantity=existing.quantity and quantity and existing.quantity+quantity
 end
end
local function craftRecipe(index,name)
 local link=GetTradeSkillItemLink and GetTradeSkillItemLink(index)
 local first,last
 if GetTradeSkillNumMade then first,last=GetTradeSkillNumMade(index)end
 local product=itemRef(link)
 local service=type(link)=='string'and link:find('enchant:',1,true)~=nil
 local recipe={name=name,product=product.id and product or nil,service=service,first=first,last=last,materials={}}
 local byItem={}
 local count=GetTradeSkillNumReagents and GetTradeSkillNumReagents(index)
 recipe.incomplete=type(count)~='number'
 for i=1,count or 0 do
  local reagent,_,quantity,have=GetTradeSkillReagentInfo(index,i)
  local item=itemRef(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(index,i),nil,reagent)
  mergeMaterial(recipe.materials,byItem,item,quantity,have)
 end
 return recipe
end
local function trainerRecipe(row)
 local minimum=E.ProfessionMinimumCraftYield and E.ProfessionMinimumCraftYield[row[1]]
 local maximum=E.ProfessionMaximumCraftYield and E.ProfessionMaximumCraftYield[row[1]]
 local recipe={name=GetSpellInfo(row[1]),product=row[4]>0 and itemRef(nil,row[4])or nil,
  service=row[4]==0,first=minimum,last=maximum or trainerMaximumYield[row[1]] or minimum,
  materials={}}
 local byItem={}
 for i=10,#row,2 do mergeMaterial(recipe.materials,byItem,itemRef(nil,row[i]),row[i+1])end
 return recipe
end
local function statusOf(record)
 local status=record and record.status
 return type(status)=='string'and status:lower():gsub('[%s%-]','_')or ''
end
local function scanItemBinding(link)
 if not bindScanner then
  bindScanner=CreateFrame('GameTooltip','StormUIProfessionBindingScanner',UIParent,'GameTooltipTemplate')
 end
 bindScanner:SetOwner(UIParent,'ANCHOR_NONE');bindScanner:ClearLines();bindScanner:SetHyperlink(link)
 local lines=bindScanner:NumLines()or 0
 local bound,binding=false,nil
 for i=2,lines do
  local region=_G['StormUIProfessionBindingScannerTextLeft'..i]
  local label=region and region:GetText()
  if label and label==ITEM_BIND_ON_EQUIP then binding='boe'end
  if label and (label==ITEM_BIND_ON_PICKUP or label==ITEM_SOULBOUND or label==ITEM_BIND_TO_ACCOUNT
   or label==ITEM_BIND_TO_BNETACCOUNT or label==ITEM_ACCOUNTBOUND or label==ITEM_QUEST_ITEM or label==ITEM_BIND_QUEST)then
   bound=true
   binding=label==ITEM_BIND_ON_PICKUP and 'bop'or nil
   break
  end
 end
 bindScanner:Hide()
 if lines>0 then return bound,binding end
end
local function cannotTrade(item)
 if not item.id then return end
 bindCache=bindCache or {}
 if bindCache[item.id]~=nil then return bindCache[item.id]end
 local _,link=GetItemInfo(item.id)
 if not link then return end
 local bound=scanItemBinding(link)
 bindCache[item.id]=bound
 return bound
end
local function unitPrice(record)
 local value=record and record.unitPrice
 if type(value)=='number'and value>=0 and value<math.huge then return value end
end
local function marketQuote(context,item)
 local key=itemKey(item)
 if not key then return {reason='Item unknown'}end
 if context.quotes[key]then return context.quotes[key]end
 local prices=context.prices
 local record=prices and prices.Get and prices.Get(item,priceAge)
 local status=statusOf(record)
 local quote={record=record}
 local bound=cannotTrade(item)
 if bound==nil and item.id then context.pending[item.id]=true end
 if status=='untradeable'or status=='not_tradeable'or status=='bound'or bound then
  quote.reason='Untradeable';quote.untradeable=true
 elseif status=='stale'then quote.reason='Stale AH data'
 elseif status=='ambiguous'then quote.reason='Multiple AH item variants'
 elseif status=='absent'or status=='empty'or status=='no_listings'or status=='no_auctions' then
  quote.reason='No AH listings'
 elseif status=='no_buyout'then quote.reason='No AH buyout'
 else
  quote.unit=unitPrice(record)
  if quote.unit then
   quote.limited=record.coverage=='partial' or record.coverage=='external' or record.coverage=='legacy'
    or record.sellers~=nil and record.sellers<3
  end
  if not quote.unit then
   quote.reason=status=='pending'and 'AH check in progress'or status=='partial'and 'AH check incomplete'or 'AH price unknown'
  end
 end
 context.quotes[key]=quote
 return quote
end
local function materialQuote(context,item,quantity,wholeBundles)
 local market=marketQuote(context,item)
 local key=itemKey(item)
 local prices=context.prices
 local vendor=key and context.vendors[key]
 if vendor==nil and key then
  vendor=prices and prices.GetVendor and prices.GetVendor(item)or false
  context.vendors[key]=vendor
 end
 local unit=unitPrice(vendor~=false and vendor)
 local stock=type(vendor)=='table'and (vendor.availableQuantity or vendor.stock)
 local unlimited=type(vendor)=='table'and (vendor.unlimited or vendor.unlimited==nil and (not stock or stock<0))
 local bundle=unit and (vendor.bundle or 1)
 local bought=quantity and bundle and math.ceil(quantity/bundle)*bundle
 if unit and vendor.available~=false and (unlimited or vendor.available and bought and stock and stock>=bought)then
  local subtotal=(wholeBundles and bought or quantity or 1)*unit
  if not market.unit or subtotal<=(quantity or 1)*market.unit then
   return {unit=unit,subtotal=subtotal,source='Vendor',record=vendor,untradeable=market.untradeable,
    limited=not unlimited}
  end
 end
 return {unit=market.unit,source=market.unit and 'AH',record=market.record,reason=market.reason,
  untradeable=market.untradeable,limited=market.limited}
end
local function priceContext()
 local prices=E.MarketPrices
 local fraction,provenance
 if prices and prices.Cut then fraction,provenance=prices.Cut()end
 if type(fraction)=='table'then provenance=fraction;fraction=provenance.fraction or provenance.rate end
 if type(fraction)~='number'or fraction<0 or fraction>1 or fraction~=fraction then fraction=nil end
 local metadata=type(provenance)=='table'and provenance or nil
 return {prices=prices,quotes={},vendors={},pending={},cut=fraction,cutMarket=metadata and metadata.market,
  cutLabel=metadata and (metadata.source or metadata.label)or type(provenance)=='string'and provenance,
  cutEstimate=metadata and (metadata.verified==false or metadata.estimated or statusOf(metadata)=='estimated')
   or type(provenance)=='string'and provenance:lower():find('estimat',1,true)~=nil}
end
local function estimate(recipe,context)
 local result={materials={},knownCost=0,missing=recipe.incomplete and 1 or 0}
 for _,item in ipairs(recipe.materials)do
  local quantity=item.quantity
  local quote=materialQuote(context,item,quantity)
  local subtotal=quantity and quantity>0 and quote.unit and quantity*quote.unit
  if subtotal then result.knownCost=result.knownCost+subtotal
  else result.missing=result.missing+1 end
  result.materials[#result.materials+1]={item=item,quote=quote,subtotal=subtotal}
  if quote.limited then result.limited=true end
 end
 if result.missing==0 then result.cost=result.knownCost end
 if not recipe.product then
  result.saleReason=recipe.service and 'Service · sale unknown'or 'Crafted item unknown'
  return result
 end
 local sale=marketQuote(context,recipe.product)
 result.sale=sale
 result.limited=result.limited or sale.limited
 if not sale.unit then result.saleReason=sale.reason;return result end
 local first,last=recipe.first,recipe.last or recipe.first
 if not first or not last or first<1 or last<first then result.saleReason='Yield unknown';return result end
 result.yield=(first+last)/2
 result.minYield,result.maxYield=first,last
 result.gross=sale.unit*result.yield
 local cut=context.cut
 if context.cutMarket and context.cutMarket~=sale.record.market then cut=nil end
 if cut then
  result.net=result.gross*(1-cut)
  result.cutText=('%.1f%% AH cut%s%s'):format(cut*100,context.cutEstimate and ' est.'or '',
  type(context.cutLabel)=='string'and (' · '..context.cutLabel)or '')
 else result.cutText='AH cut unverified · before cut'end
 if result.cost then
  result.profit=(result.net or result.gross)-result.cost
  local retained=1-(cut or 0)
  result.minProfit=first*sale.unit*retained-result.cost
  result.maxProfit=last*sale.unit*retained-result.cost
  if retained>0 then result.breakEven=math.ceil(result.cost/(result.yield*retained))end
 end
 return result
end
local function coins(copper)
 local amount=math.floor(math.abs(copper)+.5)
 local sign=copper<0 and amount>0 and '-'or ''
 return sign..(amount==0 and '0c'or GetCoinTextureString and GetCoinTextureString(amount,10)or tostring(amount)..'c')
end
local function compactCoins(copper)
 local value=math.floor(math.abs(copper)+.5)
 local g,s,c=math.floor(value/10000),math.floor(value/100)%100,value%100
 local label=g>0 and ('%dg%02ds'):format(g,s)or s>0 and ('%ds%02dc'):format(s,c)or c..'c'
 return copper<0 and value>0 and '-'..label or label
end
local function costText(result)
 if result.cost and not (result.sale and result.sale.untradeable)then return 'Est. cost '..coins(result.cost)end
end
local function profitText(result)
 if result.profit then
  local color=result.profit<0 and '|cffff8686'or '|cff89e88b'
  return color..(result.net and 'Est. profit 'or 'Est. profit before AH cut ')..coins(result.profit)..'|r'
 end
end
local function quoteText(quote)
 if not quote.unit then return quote.reason end
 local record=quote.record
 local source=quote.source=='Vendor'and 'Vendor buy'or quote.source or 'AH'
 if type(record.source)=='string'and record.source~=source and record.source~=quote.source then source=source..' · '..record.source end
 local coverage=record.coverage
 if type(coverage)=='string'and coverage~=''then source=source..' · '..coverage end
 if quote.source=='Vendor'and record.unlimited==false then source=source..' · limited stock when seen'end
 if quote.source=='AH'and type(record.sellers)=='number'then
  source=source..(record.sellers>=3 and ' · 3+ sellers' or (' · %d identified sellers'):format(record.sellers))
 end
 if type(record.time)=='number'and time then
  local minutes=math.max(0,math.floor((time()-record.time)/60))
  source=source..(minutes<1 and ' · <1m ago'or (' · %dm ago'):format(minutes))
 elseif statusOf(record)=='unverified_age'then source=source..' · age unverified'
 end
 if statusOf(record)=='unverified_identity'then source=source..' · identity unverified'end
 return source..' · '..coins(quote.unit)..' each'
end
local function pricePair(title,value,r,g,b)
 GameTooltip:AddDoubleLine(title,value,.79,.82,.87,r or 1,g or 1,b or 1)
end
local function itemName(item)
 return item.id and GetItemInfo(item.id)or item.name or item.id and ('Item '..item.id)or 'Unknown ingredient'
end
local function addPriceTooltip(result)
 local showCost=costText(result)
 if showCost then pricePair('Materials',coins(result.cost))end
 if result.gross then
  local label=result.net and 'Sale after fees'or 'Sale before fees'
  if result.yield~=1 then label=label..' ×'..('%g'):format(result.yield)end
  pricePair(label,coins(result.net or result.gross))
 end
 if result.profit then
  local loss=result.profit<0
  local title=loss and 'Est. loss'or 'Est. profit'
  if not result.net then title=title..' before fees'end
  pricePair(title,coins(math.abs(result.profit)),loss and 1 or .54,loss and .48 or .93,loss and .42 or .57)
 end
 if result.limited then GameTooltip:AddLine('Limited price data',1,.76,.34)end
 if result.yield or result.breakEven or #result.materials>0 then
  local shift=IsShiftKeyDown and IsShiftKeyDown()
  if shift and shift~=0 then
   for _,material in ipairs(result.materials)do
    local item,quote=material.item,material.quote
    local name=(item.quantity or 1)..' × '..itemName(item)
    if material.subtotal then
     pricePair(name..' · '..quote.source,coins(material.subtotal))
    else pricePair(name,quote.reason or 'No price',1,.76,.34)end
   end
   if result.breakEven then pricePair('Break-even per item',coins(result.breakEven))end
   if result.minYield and result.minYield~=result.maxYield and result.minProfit then
    pricePair('Profit range',coins(result.minProfit)..' – '..coins(result.maxProfit))
   end
   if result.cutText then GameTooltip:AddLine(result.cutText,.75,.78,.83,true)end
   if result.sale then GameTooltip:AddLine(quoteText(result.sale),.75,.78,.83,true)end
  else GameTooltip:AddLine('Shift for price details',.59,.67,.77)end
 end
end
local function bagCount(item)
 local prices=E.MarketPrices
 if prices and prices.BagCount then return prices.BagCount(item) or item.have end
 local identity=item.id or item.link or item.name
 if identity and GetItemCount then return GetItemCount(identity,false)end
 return item.have
end
local function reagentPlan(item,required,carried,mail)
 local prices=E.MarketPrices
 local suffix=prices and prices.Key and select(3,prices.Key(item))
 local bank=item.id and (not suffix or suffix==0)and inventory.Query(item.id,'bank')or nil
 local missing=required and carried and math.max(0,required-carried)
 local toBuy=missing and math.max(0,missing-mail)
 local withdraw
 if toBuy and bank and bank.complete then withdraw=math.min(toBuy,bank.count)end
 return {required=required,carried=carried,bank=bank,missing=missing,withdraw=withdraw,
  mail=math.min(mail,missing or 0),toBuy=toBuy,buyAfterWithdrawal=withdraw and toBuy-withdraw}
end
local function shoppingItems(result,crafts,context,plans)
 local targets,known,unknown,vendorCost,blocked={},0,0,0,0
 for index,material in ipairs(result.materials)do
  local item=material.item
  local have=bagCount(item)
  local target=item.quantity and item.quantity*crafts
  local journal=E.MarketJournal
  local mail=journal and journal.MailCount and journal.MailCount(item)or 0
  if plans then plans[index]=reagentPlan(item,target,have,mail)end
  local quantity=target and target-(have or 0)-mail
  if quantity and quantity>0 and itemKey(item)then
   local quote=materialQuote(context,item,quantity,true)
   if quote.source=='Vendor'then
    vendorCost=vendorCost+quote.subtotal
   elseif quote.untradeable then blocked=blocked+1
   else
    targets[#targets+1]={id=item.id,link=item.link,name=itemName(item),quantity=math.ceil(quantity),targetStock=target}
    if quote.unit then known=known+quantity*quote.unit else unknown=unknown+1 end
   end
  elseif not target or not itemKey(item)then
   blocked=blocked+1
  end
 end
 return targets,known,unknown,vendorCost,blocked
end

local function itemPriceContext(link,kind,count,maximum)
 local D=E.Disenchant
 if link and D and D.PriceContext then
  -- A variable yield is not a guaranteed stack of the average quantity.
  if maximum and count~=maximum then count=nil end
  D.PriceContext(GameTooltip,link,kind,count)
 end
end
local function learnedPriceTip(button,entry)
 local result=entry.result
 hoveredRecipe=button
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT');GameTooltip:ClearLines()
 GameTooltip:AddLine(entry.recipe.name,1,.82,.35)
 addPriceTooltip(result)
 local recipe=entry.recipe
 if recipe.product then itemPriceContext(recipe.product.link,'Makes',recipe.first,recipe.last)end
 GameTooltip:Show()
end
local function selectEntry(state,entry)
 local index=entry.index
 if entry.header then
  local name,rank,spell=selection(state)
  if entry.expanded then _G[state.collapse](index)else _G[state.expand](index)end
  _G[state.update]()
  restoreSelection(state,name,rank,spell)
 elseif state==configs.craft and IsModifiedClick and IsModifiedClick()and HandleModifiedItemClick then
  local link=GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(index)
  if link then HandleModifiedItemClick(link)end
 else _G[state.select](index)end
end
-- One batch per list, including cached items so the next AH visit can refresh them.
local function trackRecipe(items,seen,recipe,result)
 local function add(item,quote)
  if not item or not quote or quote.untradeable or quote.source=='Vendor'then return end
  local key=itemKey(item)
  if key and not seen[key]then seen[key]=true;items[#items+1]=item end
 end
 for _,material in ipairs(result.materials)do add(material.item,material.quote)end
 add(recipe.product,result.sale)
end
local function trackPrices(items)
 local market=E.AuctionHouse
 if #items>0 and market and market.TrackRecipePrices then market.TrackRecipePrices(items)end
end
local function updatePriceColumns(state,entries)
 local context=priceContext()
 local selected=_G[state.frame].selectedSkill
 local items,seen={},{}
 for _,entry in ipairs(entries)do
  if entry.recipe then
   local result=estimate(entry.recipe,context)
   entry.result,entry.tip=result,learnedPriceTip
   if not entry.tracked then
    trackRecipe(items,seen,entry.recipe,result);entry.tracked=true
   end
   entry.costLabel=result.cost and not (result.sale and result.sale.untradeable)and compactCoins(result.cost)or ''
   entry.detail=result.profit and ((result.profit<0 and '|cffff8686'or '|cff89e88b')..(result.net and ''or '*')..compactCoins(result.profit)..'|r')or ''
   entry.selected=selected==entry.index
  end
 end
 trackPrices(items)
 if state.sort then
  local field,descending=state.sort,state.descending
  table.sort(entries,function(a,b)
   local first,second=a.result[field],b.result[field]
   if first==second then
    if a.recipe.name==b.recipe.name then return a.index<b.index end
    return a.recipe.name<b.recipe.name
   end
   if first==nil then return false end
   if second==nil then return true end
   if descending then return first>second end
   return first<second
  end)
 end
 state.listPending=context.pending
end

local function updateSearch(state)
 local craft=state==configs.craft
 local pricing=craft and pricingEnabled()
 if state.busy or not state.box or not _G[state.frame]:IsShown()then return end
 local list=state.list
 local query=enabled(state)and state.query or ''
 if query==''and not pricing then list:Hide();return end
 if not pricing or not state.learnedEntries then
  if craft and (query~=''or state.sort)then updateExpandedRows(state,true)end
  local entries,header={},''
  for index=1,_G[state.count]()do
   local name,sub,third,expanded=_G[state.info](index)
   local kind=craft and sub or third
   if kind=='header'then
    header=name or''
    if pricing and not state.sort and query==''then
     local open=expanded==1 or expanded==true
     entries[#entries+1]={label=header,color=gold,index=index,
      header=true,expanded=open,click=function(entry)selectEntry(state,entry)end}
    end
   elseif name then
    local rank=not craft and GetTrainerServiceSkillReq and tonumber((select(2,GetTrainerServiceSkillReq(index))))
    local subtitle=craft and ''or sub or''
    if queryMatches(query,name,header,subtitle,tostring(rank or''))then
     local color=craft and TradeSkillTypeColor and TradeSkillTypeColor[kind]
     entries[#entries+1]={label=name,detail=rank and rank>0 and tostring(rank)or subtitle,
      color=color and {color.r,color.g,color.b}or trainerColors[kind]or ordinary,index=index,
      recipe=pricing and craftRecipe(index,name),click=function(entry)selectEntry(state,entry)end}
    end
   end
  end
  state.learnedEntries=pricing and entries or nil
  if pricing then updatePriceColumns(state,entries)end
  list:Show();list:Refresh(entries)
 else
  local entries=state.learnedEntries
  if state.marketDirty then updatePriceColumns(state,entries)
  else
   local selected=TradeSkillFrame.selectedSkill
   for _,entry in ipairs(entries)do entry.selected=entry.recipe and entry.index==selected end
  end
  list:Show();list:Refresh(entries)
 end
 state.marketDirty=nil
end

local function trainerInfo(index)
 local name,_,kind=GetTrainerServiceInfo(index)
 if not name or kind=='header'then return end
 local skill,rank=GetTrainerServiceSkillReq(index)
 local key=skillKey(skill)or(GetTrainerServiceSkillLine and skillKey(GetTrainerServiceSkillLine(index)))
 local recipes=data()
 if not recipes then return end
 local byName=B.byName
 if not byName then byName={};B.byName=byName end
 local function lookup(owner,rows)
  local names=byName[owner]
  if not names then
   names={};byName[owner]=names
   for _,row in ipairs(rows)do
    local label=GetSpellInfo(row[1])
    if label then
     local previous=names[label]
     if not previous or row[6]%2==1 and previous[6]%2==0 then names[label]=row end
    end
   end
  end
  return names[name]
 end
 if key and recipes[key]then return lookup(key,recipes[key]),tonumber(rank)end
 local found
 for owner,rows in pairs(recipes)do
  local entry=lookup(owner,rows)
  if entry and found then return end
  found=entry or found
 end
 return found,tonumber(rank)
end

local function markTrainerRows()
 if not (IsTradeskillTrainer and IsTradeskillTrainer())or not data()then return end
 for index=1,GetNumTrainerServices()do
  local row,rank=trainerInfo(index)
  if row then trainerSeen[row[1]]=rank or row[3]end
 end
end

updateExpandedRows=function(state,recheck)
 local expanded=state.query~=''or state.sort~=nil
 if expanded and state==configs.craft then
  local profession=GetTradeSkillLine()
  if state.restoreProfession~=profession then state.restore=nil;state.restoreProfession=profession end
 end
 if expanded==(state.restore~=nil)and not recheck then return end
 state.busy=true
 local name,rank,id=selection(state)
 if expanded then
  local opened=openHeaders(state)
  if state.restore then
   if not next(opened)then state.busy=false;return end
   for header in pairs(opened)do state.restore[header]=true end
  else state.restore=opened end
 else
  if state==configs.craft and name and TradeSkillFrame:IsVisible()then
   for i=TradeSkillFrame.selectedSkill-1,1,-1 do
    local header,kind=GetTradeSkillInfo(i)
    if kind=='header'then state.restore[header]=nil;break end
   end
  end
  closeHeaders(state,state.restore);state.restore=nil
  _G[state.update]()
 end
 restoreSelection(state,name,rank,id)
 if state==configs.trainer and expanded then markTrainerRows()end
 state.busy=false
 if state==configs.craft then scheduleRefresh(state)end
end
local function setQuery(state,value)
 if state.busy or state.query==value then return end
 state.query=value;state.learnedEntries=nil
 updateExpandedRows(state)
 state.list:ResetScroll();state.busy=false
 updateSearch(state)
end

local function sortRecipes(state,field)
 if not pricingEnabled()then return end
 if state.sort==field and field then state.descending=not state.descending
 else state.sort=field;state.descending=field=='profit'end
 state.learnedEntries=nil
 updateExpandedRows(state)
 state.list:ResetScroll()
 updateSearch(state)
end

local function acquire(row)
 if trainerSeen[row[1]]then return 'Trainer · verified in game'end
 local flags=row[6]
 local names={}
 if flags%2>=1 then names[#names+1]='Trainer'end
 if flags%4>=2 then names[#names+1]='Vendor'end
 if flags%8>=4 then names[#names+1]='Drop'end
 if flags%16>=8 then names[#names+1]='AH possible'end
 if #names==0 then
  return row[7]>0 and 'Recipe item · source unverified'or'Source unknown on Epoch'
 end
 return table.concat(names,' · ')..' (WotLK reference)'
end

local function watchComparison(button,paint,value)
 local rack=E.ItemRackIntegration
 if rack and rack.WatchItemTooltip then rack.WatchItemTooltip(button,paint,value)end
end
local function recipeProfit(row)
 if not pricingEnabled()or row[4]<=0 then return end
 local recipe=trainerRecipe(row)
 local result=estimate(recipe,priceContext())
 local items={}
 trackRecipe(items,{},recipe,result);trackPrices(items)
 return profitText(result)
end

-- Index by the item that teaches the recipe. An ambiguous plan has no reliable match.
local plans,planSource
local function isRecipeClass(class)
 return class and (class=='Recipe'or class==ITEM_CLASS_RECIPE or class==select(6,GetItemInfo(7288)))
end
local function isRecipeItem(item)
 local class=GetItemInfo and select(6,GetItemInfo(item))
 return isRecipeClass(class),class
end
local function planFor(item)
 local source=E.ProfessionRecipes
 if not source then return end
 if source~=planSource then
  planSource=source;plans={}
  for _,recipes in pairs(source)do
   for _,row in ipairs(recipes)do
    local plan=row[7]
    if plan>0 then
     local previous=plans[plan]
     if previous==nil or previous and previous[1]==row[1]then plans[plan]=row
     else plans[plan]=false end
    end
   end
  end
 end
 return plans[item]
end

local function lookupPlan(item,link)
 local row=planFor(item)
 if row~=nil then return row,true end
 local recipe,class=isRecipeItem(link)
 return nil,recipe,class
end
local function findPlan(item,link)
 local row,recipe=lookupPlan(item,link)
 if recipe and not E.ProfessionRecipes and not InCombatLockdown()then
  if data()then row=planFor(item)end
 end
 return row,recipe
end

local function planTip(tip)
 if tip.stormRecipeProfit or not pricingEnabled()then return end
 local _,link=tip:GetItem()
 local item=link and tonumber(link:match('item:(%d+)'))
 if not item then return end
 local row
 if E.ProfessionRecipes then row=planFor(item)else row=findPlan(item,link)end
 if not row then return end
 local profit=recipeProfit(row)
 if profit then tip.stormRecipeProfit=true;tip:AddLine(profit,1,1,1,true)end
end
local function hookPlanTip(tip)
 if not tip or not tip.HookScript then return end
 tip:HookScript('OnTooltipSetItem',planTip)
 tip:HookScript('OnTooltipCleared',function(self)self.stormRecipeProfit=nil end)
end
hookPlanTip(GameTooltip)
hookPlanTip(ItemRefTooltip)

local recipeStatuses={
 learned={mark='[L]',label='Learned',color=canLearn},
 owned={mark='[O]',label='Already owned',color={.55,.82,1}},
 missing={mark='[M]',label='Missing',color=gold},
 skill={mark='[S]',label='Insufficient skill',color={1,.55,.4}},
 unknown={mark='[?]',label='Status unknown',color=locked},
}
local function ownTradeSkill()
 return TradeSkillFrame and TradeSkillFrame:IsVisible()and GetTradeSkillLine
  and not (IsTradeSkillLinked and IsTradeSkillLinked())
end
local function professionName(key)
 local spell=key==186 and 2575 or keys[key]
 return spell and GetSpellInfo(spell)
end
local function playerProfessions()
 local ranks={}
 if GetNumSkillLines and GetSkillLineInfo then
  for index=1,GetNumSkillLines()do
   local name,header,_,rank=GetSkillLineInfo(index)
   if not (header==true or header==1)and type(rank)=='number'and rank>0 then
    local key=skillKey(name)
    if key then ranks[key]=rank end
   end
  end
 end
 if ownTradeSkill()then
  local name,rank=GetTradeSkillLine()
  local key=skillKey(name)
  if key and type(rank)=='number'and rank>0 then ranks[key]=rank end
 end
 return ranks
end
local nativeLearned={}
local merchantButton,merchantPane

local client=E.Client or {}
local function containerLink(bag,slot)
 if GetContainerItemLink then return GetContainerItemLink(bag,slot)end
 if client.GetContainerItem then
  local _,link=client.GetContainerItem(bag,slot)
  return link
 end
end
local function itemID(link)
 local id=type(link)=='string'and tonumber(link:match('item:(%d+)'))
 return id and id>0 and id or nil
end

do
 local lastBag=NUM_BAG_SLOTS or 4
 local lastBankBag=lastBag+(NUM_BANKBAGSLOTS or 7)
 local bankContainer=BANK_CONTAINER or -1
 local driver=CreateFrame('Frame')
 local changeEvents={'BAG_UPDATE','PLAYERBANKSLOTS_CHANGED','PLAYERBANKBAGSLOTS_CHANGED'}
 local live,pending,waiting,lastSeen={},{},{},{}
 local liveRealm,liveName,bankOpen,entered,active,recording

 local function historyEnabled()
  return E.ModuleEnabled('interface')and E.Settings('interface').inventoryHistory~=false
 end

 local function identity()
  local realm=GetRealmName and GetRealmName()
  local name=UnitName and UnitName('player')
  if type(realm)=='string'and realm:find('%S')and type(name)=='string'and name:find('%S')
   and name~=UNKNOWNOBJECT then return realm,name end
 end

 local function savedRealm(realm,create)
  local db=EpochModsStormscionDB
  if type(db)~='table'then return end
  local history=db.inventoryHistory
  if type(history)~='table'then
   if not create then return end
   history={};db.inventoryHistory=history
  end
  local records=history[realm]
  if type(records)=='table'then return records end
  if create then records={};history[realm]=records;return records end
 end

 local function visibleRecord(records,realm,name,player)
  local record=records and records[name]
  if type(record)~='table'or record.hidden then return end
  if name~=player then
   -- Respect opt-outs saved before inventory records had a visibility flag.
   local characters=EpochModsStormscionDB.characters
   local character=type(characters)=='table'and characters[name..' - '..realm]
   local settings=type(character)=='table'and character.interface
   if type(settings)=='table'and settings.inventoryHistory==false then return end
  end
  return record
 end

 local function refreshStorage()
  if configs.craft.box then scheduleRefresh(configs.craft)end
  if inventory.RefreshSearch then inventory.RefreshSearch()end
 end

 local function addContainer(items,bag,required)
  local size=client.GetContainerNumSlots(bag)
  if type(size)~='number'or size<0 then return end
  if size==0 then
   -- An equipped bag can report no slots while its contents are loading.
   return not required and not (ContainerIDToInventoryID and GetInventoryItemTexture
    and GetInventoryItemTexture('player',ContainerIDToInventoryID(bag)))
  end
  for slot=1,size do
   local item,_,count,locked,present=client.GetContainerItem(bag,slot)
   if present then
    if locked or type(item)~='number'or item<=0 or type(count)~='number'or count<=0 then return end
    items[item]=(items[item]or 0)+count
   end
  end
  return true
 end

 local function scan(source)
  local isBank=source=='bank'
  local items={}
  if not addContainer(items,isBank and bankContainer or 0,true)then return end
  for bag=isBank and lastBag+1 or 1,isBank and lastBankBag or lastBag do
   if not addContainer(items,bag)then return end
  end
  return {items=items,seen=time and time()}
 end

 local function watchIncomplete()
  for _,event in ipairs({'GET_ITEM_INFO_RECEIVED','ITEM_LOCK_CHANGED'})do
   if next(waiting)then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
  end
 end

 local function flush()
  driver:SetScript('OnUpdate',nil)
  local realm,name=identity()
  if liveRealm~=realm or liveName~=name then live,lastSeen={},{};liveRealm,liveName=realm,name end
  local save=historyEnabled()
  local bankChanged=pending.bank
  for source in pairs(pending)do
   local snapshot=realm and (source~='bank'or bankOpen)and scan(source)or nil
   live[source]=snapshot
   if snapshot then lastSeen[source]=snapshot.seen end
   waiting[source]=not snapshot or nil
   if save and snapshot and snapshot.seen and snapshot.seen>0 then
    local records=savedRealm(realm,true)
    if records then
     if type(records[name])~='table'then records[name]={}end
     records[name][source]=snapshot
    end
   end
  end
  pending={}
  watchIncomplete()
  if bankChanged then refreshStorage()
  elseif inventory.RefreshSearch then inventory.RefreshSearch()end
  if merchantPane and merchantPane:IsVisible()then merchantPane:RefreshSoon()end
 end

 local function queue(source)
  if not active then return end
  live[source]=nil
  if source=='bank'and not bankOpen then return end
  pending[source]=true
  driver:SetScript('OnUpdate',flush)
 end

 function inventory.Apply()
  local wasActive,wasRecording=active,recording
  recording=historyEnabled()
  local realm,name=identity()
  local records=realm and savedRealm(realm)
  local record=records and records[name]
  if type(record)=='table'then
   record.hidden=E.Settings('interface').inventoryHistory==false or nil
  end
  if not recording and GameTooltip and GameTooltip.stormInventoryHistory then GameTooltip:Hide()end
  active=entered and client.GetContainerNumSlots and client.GetContainerItem
   and (recording or catalogueEnabled()or pricingEnabled()and TradeSkillFrame and TradeSkillFrame:IsVisible())or false
  if active~=wasActive then
   for _,event in ipairs(changeEvents)do
    if active then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
   end
  end
  if not active then
   live,pending,waiting,lastSeen={},{},{},{}
   driver:SetScript('OnUpdate',nil)
   watchIncomplete()
  elseif entered and (not wasActive or recording and not wasRecording)then
   queue('bags')
   if bankOpen then queue('bank')end
  end
  if recording~=wasRecording then refreshStorage()
  elseif inventory.RefreshSearch then inventory.RefreshSearch()end
 end

 for _,event in ipairs({'PLAYER_ENTERING_WORLD','PLAYER_LOGOUT','BANKFRAME_OPENED','BANKFRAME_CLOSED'})do
  driver:RegisterEvent(event)
 end
 driver:SetScript('OnEvent',function(_,event,bag)
  if event=='PLAYER_ENTERING_WORLD'then
   local realm,name=identity()
   if realm~=liveRealm or name~=liveName then
    live,pending,waiting,lastSeen={},{},{},{};bankOpen=nil
    if GameTooltip and GameTooltip.stormInventoryHistory then GameTooltip:Hide()end
   end
   entered=true;inventory.Apply();queue('bags')
  elseif event=='PLAYER_LOGOUT'then
   if next(pending)then flush()end
  elseif event=='BANKFRAME_OPENED'then
   bankOpen=true;queue('bank');refreshStorage()
  elseif event=='BANKFRAME_CLOSED'then
   bankOpen=false;pending.bank=nil;waiting.bank=nil;lastSeen.bank=nil
   watchIncomplete();refreshStorage()
  elseif event=='BAG_UPDATE'then
   if type(bag)=='number'and bag>=0 and bag<=lastBag then queue('bags')
   elseif bag==bankContainer or type(bag)=='number'and bag>lastBag and bag<=lastBankBag then queue('bank')end
  elseif event=='PLAYERBANKSLOTS_CHANGED'or event=='PLAYERBANKBAGSLOTS_CHANGED'then
   queue('bank')
  else
   for source in pairs(waiting)do queue(source)end
  end
 end)

 local function count(snapshot,item)
  if type(snapshot)~='table'or type(snapshot.items)~='table'then return end
  local value=snapshot.items[item]
  if value==nil then return 0 end
  if type(value)=='number'and value>=0 and value%1==0 then return value end
 end

 local function savedSnapshot(record,source)
  local snapshot=record and record[source]
  if type(snapshot)=='table'and type(snapshot.items)=='table'and type(snapshot.seen)=='number'
   and snapshot.seen>0 then return snapshot end
 end

 local function observation(source,character,realm)
  local currentRealm,player=identity()
  if not currentRealm or realm and realm~=currentRealm then return end
  character=character or player
  local current=character==player
  local records=historyEnabled()and savedRealm(currentRealm)
  local record=visibleRecord(records,currentRealm,character,player)
  if not current and not record then return end
  local saved=savedSnapshot(record,source)
  local open=current and (source=='bags'or bankOpen)
  local observed=open and currentRealm==liveRealm and player==liveName
  local latest=observed and live[source]
  local snapshot=latest or not open and saved
  local seen=observed and lastSeen[source]or saved and saved.seen
  local checking=open and (pending[source]or waiting[source])or false
  return currentRealm,character,snapshot,latest and true or false,checking,seen
 end

 -- A saved count describes the last complete observation at seen.
 -- An open source undergoing a scan reports no current count or location.
 function inventory.Query(item,source,character,realm)
  if (source~='bags'and source~='bank')or type(item)~='number'or item<=0 or item%1~=0 then return end
  local matchedRealm,name,snapshot,isLive,checking,seen=observation(source,character,realm)
  if not matchedRealm then return end
  local quantity=count(snapshot,item)
  return {count=quantity,source=source,character=name,realm=matchedRealm,
   seen=seen,
   complete=quantity~=nil,live=isLive,checking=checking}
 end

 function inventory.FindItems(query,character,realm)
  local matches,pending,checked={},{},{}
  for _,source in ipairs({'bags','bank'})do
   local _,_,snapshot=observation(source,character,realm)
   if snapshot then
    for item,quantity in pairs(snapshot.items)do
     if type(item)=='number'and item>0 and item%1==0 and type(quantity)=='number'and quantity>0
      and not checked[item]then
      checked[item]=true
      local name=GetItemInfo(item)
      if not name then pending[item]=true
      elseif name:lower()==query then matches[#matches+1]=item end
     end
    end
   end
  end
  table.sort(matches)
  return matches,pending
 end

 function inventory.Characters()
  local realm,player=identity()
  if not realm or not historyEnabled()then return {} end
  local names,records={},savedRealm(realm)
  for name in pairs(records or {})do
   if type(name)=='string'and name~=player then
    local record=visibleRecord(records,realm,name,player)
    if savedSnapshot(record,'bags')or savedSnapshot(record,'bank')then names[#names+1]=name end
   end
  end
  table.sort(names)
  table.insert(names,1,player)
  return names,realm
 end

 function inventory.CanBrowse()
  return identity()~=nil and historyEnabled()
 end
 E.InventorySnapshots={Query=inventory.Query,Characters=inventory.Characters}

 function inventory.Count(item)
  local realm,name=identity()
  if realm and realm==liveRealm and name==liveName then return count(live.bags,item),count(live.bank,item)end
 end

 local function sourceText(snapshot,item)
  local quantity=count(snapshot,item)
  if not quantity then return 'unknown' end
  return tostring(quantity)
 end

 function inventory.Tooltip(tip,item)
  if tip.stormInventoryHistory or not historyEnabled()then return end
  local realm,player=identity()
  if not realm then return end
  local records=savedRealm(realm)or {}
  local names,owners=inventory.Characters(),{}
  table.remove(names,1)
  for _,name in ipairs(names)do
   local record=records[name]
   owners[name]=(count(savedSnapshot(record,'bags'),item)or 0)>0 or (count(savedSnapshot(record,'bank'),item)or 0)>0
  end
  table.sort(names,function(a,b)
   if owners[a]~=owners[b]then return owners[a]end
   return a<b
  end)
  table.insert(names,1,player)
  tip.stormInventoryHistory=true
  tip:AddLine('Inventory snapshots',.55,.82,1)
  local limit=IsShiftKeyDown and IsShiftKeyDown()and #names or 4
  for index,name in ipairs(names)do
   if index>limit then
    tip:AddLine(('Alt+Shift for %d more characters'):format(#names-limit),.65,.8,1)
    break
   end
   local record=visibleRecord(records,realm,name,player)
   tip:AddLine(('%s · Bags %s · Bank %s'):format(name,
    sourceText(savedSnapshot(record,'bags'),item),sourceText(savedSnapshot(record,'bank'),item)),1,1,1,true)
  end
  return true
 end
end

local function scanAge(seen)
 if not seen or not time then return '' end
 local minutes=math.floor(math.max(0,time()-seen)/60)
 if minutes==0 then return 'less than a minute ago' end
 if minutes<60 then return minutes..' min ago' end
 if minutes<1440 then return math.floor(minutes/60)..' h ago' end
 return math.floor(minutes/1440)..' d ago'
end

do
 local bags=E.Bags and E.Bags.QoL
 if bags then
  local launcher,panel

  local function sourceDetail(label,record)
   if not record or not record.complete then
    if record and record.checking then return label..' · Checking…' end
    return label..' · Unknown'
   end
   local state=record.live and 'live'or 'saved '..scanAge(record.seen)
   return ('%s · %d (%s)'):format(label,record.count,state)
  end

  local function refresh()
   if not launcher then return end
   local icon=bags.searchBox.searchIcon
   if not inventory.CanBrowse()then
    if icon then icon:Show()end
    if panel then panel:Hide()end
    launcher:Hide()
    return
   end
   if icon then icon:Hide()end
   launcher:Show()
   if not panel or not panel:IsShown()then return end
   local names,realm=inventory.Characters()
   if panel.realm~=realm then panel:Hide();return end
   local character
   for _,name in ipairs(names)do if name==panel.character then character=name;break end end
   panel.character=character or names[1]
   panel.picker:SetText(panel.character..'  ▾')
   local query=panel.query
   local id=query and (query:match('^%d+$')or query:match('^item:(%d+)')or query:match('|hitem:(%d+)'))
   id=tonumber(id)
   local matches,pending
   if id and id>0 and id<=2147483647 then matches={id};pending={[id]=true}
   elseif query and query~=''then matches,pending=inventory.FindItems(query,panel.character,realm)
   else matches,pending={},{} end
   panel.matches,panel.pending=matches,pending
   local selected
   for _,item in ipairs(matches)do if item==panel.item then selected=item;break end end
   selected=selected or matches[1];panel.item=selected
   if selected then
    local name=GetItemInfo(selected)
    if name then panel.pending[selected]=nil end
    panel.label:SetText(name and ('%s  (#%d)'):format(name,selected)or ('Item #%d'):format(selected))
    panel.bags:SetText(sourceDetail('Bags',inventory.Query(selected,'bags',panel.character,realm)))
    panel.bank:SetText(sourceDetail('Bank',inventory.Query(selected,'bank',panel.character,realm)))
   else
    panel.label:SetText(query and query~=''and 'No exact match in available scans.'or 'Enter an item ID or exact name.')
    panel.bags:SetText('');panel.bank:SetText('')
   end
   if #matches>1 then panel.variants:Show()else panel.variants:Hide()end
  end
  inventory.RefreshSearch=refresh

  local function openMenu(button,options,selected,choose)
   panel.menu=E.ResourceChoiceMenu(button,options,selected,choose)
  end
  local function makePanel(box)
   local frame=CreateFrame('Frame',nil,box)
   frame:SetSize(260,165);frame:SetFrameStrata('DIALOG')
   frame:SetPoint('TOPRIGHT',box,'BOTTOMRIGHT',0,-4)
   frame:SetClampedToScreen(true);frame:EnableMouse(true)
   E.CPA.SetPanelAppearance(frame,'window')
   local function label(font,y,width)
    local text=frame:CreateFontString(nil,'OVERLAY',font)
    text:SetPoint('TOPLEFT',12,-y);text:SetWidth(width);text:SetJustifyH('LEFT')
    return text
   end
   label('GameFontNormal',12,218):SetText('Character inventory')
   local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton')
   close:SetPoint('TOPRIGHT',-2,-2)
   close:SetScript('OnClick',function()frame:Hide()end)
   local picker=CreateFrame('Button',nil,frame,'UIPanelButtonTemplate')
   frame.picker=picker;picker:SetSize(236,20);picker:SetPoint('TOPLEFT',12,-32)
   picker:SetScript('OnClick',function(self)
    local names,realm=inventory.Characters()
    if realm~=frame.realm then frame:Hide();return end
    local options={}
    for index,name in ipairs(names)do
     options[#options+1]={value=name,label=index==1 and name..' (current)'or name}
    end
    openMenu(self,options,frame.character,function(name)frame.character=name;frame.item=nil;refresh()end)
   end)
   local search=E.UISearch.NativeInput(frame,170,100)
   frame.search=search;search:SetPoint('TOPLEFT',16,-58)
   local submit=E.UISearch.Attach(search,{native=true,placeholder='Item ID or exact name',
    onChange=function()frame.query=nil;refresh()end,
    onSubmit=function(value)frame.query=value:lower():match('^%s*(.-)%s*$');frame.item=nil;refresh()end})
   local find=CreateFrame('Button',nil,frame,'UIPanelButtonTemplate')
   find:SetSize(56,20);find:SetPoint('LEFT',search,'RIGHT',6,0);find:SetText('Find')
   find:SetScript('OnClick',submit)
   frame.label=label('GameFontNormalSmall',88,171)
   frame.bags=label('GameFontHighlightSmall',122,236)
   frame.bank=label('GameFontHighlightSmall',140,236)
   local variants=CreateFrame('Button',nil,frame,'UIPanelButtonTemplate')
   frame.variants=variants;variants:SetSize(64,20);variants:SetPoint('TOPRIGHT',-12,-86)
   variants:SetText('Matches')
   variants:SetScript('OnClick',function(self)
    local options={}
    for _,item in ipairs(frame.matches)do
     options[#options+1]={value=item,label=('%s (#%d)'):format(GetItemInfo(item)or 'Item',item)}
    end
    openMenu(self,options,frame.item,function(item)frame.item=item;refresh()end)
   end)
   frame:SetScript('OnEvent',function(_,_,item,success)
    if success~=false and frame.pending and frame.pending[item]then refresh()end
   end)
   frame:SetScript('OnHide',function()
    frame:UnregisterEvent('GET_ITEM_INFO_RECEIVED')
    if frame.menu and (frame.menu.anchor==picker or frame.menu.anchor==variants)then E.HideChoiceMenu()end
    frame.realm,frame.character,frame.query,frame.item,frame.matches,frame.pending,frame.menu=nil,nil,nil,nil,nil,nil,nil
    search:ClearFocus()
    picker:SetText('');frame.label:SetText('');frame.bags:SetText('');frame.bank:SetText('')
   end)
   frame:Hide()
   E.CPA.RegisterEscapeWindow(frame)
   return frame,submit
  end

  local function attach()
   local box=bags.searchBox
   if box and not launcher then
    launcher=CreateFrame('Button',nil,box)
    launcher:SetSize(14,14);launcher:SetPoint('LEFT',box,'LEFT',-2,0)
    launcher:SetFrameLevel(box:GetFrameLevel()+1)
    launcher:SetNormalTexture([[Interface\Common\UI-Searchbox-Icon]])
    launcher:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]])
    launcher:SetScript('OnEnter',function(self)
     GameTooltip:SetOwner(self,'ANCHOR_LEFT');GameTooltip:SetText('Search inventory by character')
     GameTooltip:AddLine('Click to look up an item in bags and previously visited banks on this realm.',.84,.85,.89,true)
     GameTooltip:Show()
    end)
    launcher:SetScript('OnLeave',clearTip);launcher:SetScript('OnHide',clearTip)
    local submit
    launcher:SetScript('OnClick',function(self)
     if panel and panel:IsShown()then panel:Hide();return end
     local names,realm=inventory.Characters()
     if not realm then return end
     if not panel then panel,submit=makePanel(box)end
     panel.realm,panel.character=realm,names[1]
     panel.search:SetText(box:GetText()or '')
     panel:Show();panel:RegisterEvent('GET_ITEM_INFO_RECEIVED');submit()
     clearTip(self)
    end)
    box:HookScript('OnHide',function()if panel then panel:Hide()end end)
   end
   refresh()
  end
  E.InventorySnapshots.AttachSearch=attach
  attach()
 end
end

local function recipeStatus(row,item,ranks)
 if nativeLearned[item]then return recipeStatuses.learned end
 if not row then return recipeStatuses.unknown end
 local spell,skill,required=row[1],row[2],row[3]
 if IsSpellKnown and IsSpellKnown(spell)then return recipeStatuses.learned end
 local bags,bank=inventory.Count(item)
 -- The client can confirm a copy before a scan finishes. A zero may omit the bank.
 local count=GetItemCount and GetItemCount(item,true)
 if (bags and bags>0)or (bank and bank>0)or (type(count)=='number'and count>0)then return recipeStatuses.owned end
 local rank=ranks[skill]
 if required>0 and rank and rank<required then return recipeStatuses.skill end
 if required>0 and rank and bags==0 and bank==0 and IsSpellKnown and GetSpellInfo(spell)then return recipeStatuses.missing end
 return recipeStatuses.unknown
end
local function statusLine(tip,status,row)
 local skill=row and professionName(row[2])
 local requirement=skill and (row[3]>0 and (' · %s (%d)'):format(skill,row[3])or ' · '..skill)or ''
 local color=status.color
 tip:AddLine(status.mark..' '..status.label..requirement,color[1],color[2],color[3],true)
end

local function addRecipeStatus(tip,item,link,owned)
 if tip.stormRecipeStatus or not catalogueEnabled()then return end
 local row,recipe=findPlan(item,link)
 if not row and not recipe then return end
 local status=recipeStatus(row,item,playerProfessions())
 if row and owned and status~=recipeStatuses.learned then status=recipeStatuses.owned end
 -- The native tooltip can confirm learned recipes even when the spellbook is incomplete.
 if ITEM_SPELL_KNOWN and tip.GetName then
  local name=tip:GetName()
  for index=2,name and tip:NumLines()or 0 do
   local line=_G[name..'TextLeft'..index]
   if line and line:GetText()==ITEM_SPELL_KNOWN then
    status=recipeStatuses.learned
    if not nativeLearned[item]then
     nativeLearned[item]=true
     if merchantPane and merchantPane:IsVisible()then merchantPane:RefreshSoon()end
    end
    break
   end
  end
 end
 tip.stormRecipeStatus=true
 statusLine(tip,status,row)
 return true
end

local function detailsHeld()return IsAltKeyDown and IsAltKeyDown()end
local function itemTooltip(tip,link,owned,method,a,b)
 local item=itemID(link)
 if not item or tip:NumLines()==0 then return end
 -- Rebuild the original item source on modifier changes so native lines survive.
 tip.stormDetailMethod,tip.stormDetailA,tip.stormDetailB=method,a,b
 tip.stormDetailOwner=tip:GetOwner()
 if not detailsHeld()then return end
 local status=addRecipeStatus(tip,item,link,owned)
 local history=inventory.Tooltip(tip,item)
 if status or history then tip:Show()end
end
if GameTooltip and GameTooltip.HookScript and hooksecurefunc then
 local driver=CreateFrame('Frame')
 driver:RegisterEvent('MODIFIER_STATE_CHANGED')
 driver:SetScript('OnEvent',function(_,_,key)
  local tip=GameTooltip
  local row=hoveredRecipe
  if (key=='LSHIFT'or key=='RSHIFT')and row and row.entry and row.entry.tip==learnedPriceTip
   and row:IsVisible()and tip:IsShown()and tip:GetOwner()==row then
   learnedPriceTip(row,row.entry)
   return
  end
  local method=tip.stormDetailMethod
  if not method or not tip:IsShown()or tip:GetOwner()~=tip.stormDetailOwner then return end
  if key~='LALT'and key~='RALT'and not(detailsHeld()and (key=='LSHIFT'or key=='RSHIFT'))then return end
  local owner=tip.stormDetailOwner
  if owner and type(owner.UpdateTooltip)=='function'then owner:UpdateTooltip()
  elseif method=='SetAuctionSellItem'then tip:SetAuctionSellItem()
  elseif tip.stormDetailB~=nil then tip[method](tip,tip.stormDetailA,tip.stormDetailB)
  else tip[method](tip,tip.stormDetailA)end
  if tip:NumLines()>0 then tip:Show()end
 end)
 local function clearStatus(tip)
  tip.stormRecipeStatus=nil;tip.stormInventoryHistory=nil
  tip.stormDetailMethod,tip.stormDetailA,tip.stormDetailB,tip.stormDetailOwner=nil,nil,nil,nil
 end
 GameTooltip:HookScript('OnTooltipCleared',clearStatus)
 GameTooltip:HookScript('OnHide',clearStatus)
 if GameTooltip.SetBagItem then
  hooksecurefunc(GameTooltip,'SetBagItem',function(tip,bag,slot)
   itemTooltip(tip,containerLink(bag,slot),true,'SetBagItem',bag,slot)
  end)
 end
 if GameTooltip.SetInventoryItem then
  hooksecurefunc(GameTooltip,'SetInventoryItem',function(tip,unit,slot)
   if unit~='player'then return end
   local owner=tip:GetOwner()
   local name=owner and owner:GetName()
   local button=name and tonumber(name:match('^BankFrameItem(%d+)$'))
   if button and (not BankButtonIDToInvSlotID or slot==BankButtonIDToInvSlotID(button))then
    itemTooltip(tip,containerLink(BANK_CONTAINER or -1,button),true,'SetInventoryItem',unit,slot)
   end
  end)
 end
 if GameTooltip.SetMerchantItem then
  hooksecurefunc(GameTooltip,'SetMerchantItem',function(tip,index)
   if GetMerchantItemLink then itemTooltip(tip,GetMerchantItemLink(index),nil,'SetMerchantItem',index)end
  end)
 end
 if GameTooltip.SetAuctionItem then
  hooksecurefunc(GameTooltip,'SetAuctionItem',function(tip,kind,index)
   if GetAuctionItemLink then itemTooltip(tip,GetAuctionItemLink(kind,index),nil,'SetAuctionItem',kind,index)end
  end)
 end
 if GameTooltip.SetAuctionSellItem then
  hooksecurefunc(GameTooltip,'SetAuctionSellItem',function(tip)
   local _,link=tip:GetItem()
   itemTooltip(tip,link,true,'SetAuctionSellItem')
  end)
 end
 GameTooltip:HookScript('OnTooltipSetItem',function(tip)
   local market=E.AuctionHouse
   local owner=market and market.market and tip:GetOwner()
   if not (owner and owner.lot)then return end
   local _,link=tip:GetItem()
   if owner.lot.link~=link then return end
   local selling
   while owner do
    if owner==market.sell then selling=true end
    if owner==market.market then itemTooltip(tip,link,selling,'SetHyperlink',link);return end
    owner=owner:GetParent()
   end
 end)
end

local catalogueBindings={}
local sourceIcons={
 trainer=[[Interface\Icons\INV_Misc_Book_09]],
 bop=[[Interface\Icons\INV_Scroll_03]],
 boe=[[Interface\Icons\INV_Misc_Note_01]],
 unknown=[[Interface\Icons\INV_Misc_QuestionMark]],
}

local function recipeTip(button,entry)
 local row=entry.recipe
 hoveredRecipe=button
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 GameTooltip:ClearLines()
 local waiting
 if row[4]>0 then
  local _,link=GetItemInfo(row[4])
  waiting=not link
  link=link or ('item:%d:0:0:0:0:0:0:0'):format(row[4])
  GameTooltip:SetHyperlink(link)
  itemPriceContext(link,'Makes',E.ProfessionMinimumCraftYield and E.ProfessionMinimumCraftYield[row[1]],
   E.ProfessionMaximumCraftYield and E.ProfessionMaximumCraftYield[row[1]]or trainerMaximumYield[row[1]])
 else GameTooltip:SetSpellByID(row[1])end
 if not GameTooltip:NumLines() or GameTooltip:NumLines()==0 then GameTooltip:AddLine(entry.label,1,.82,.35)end
 GameTooltip:AddLine(' ')
 local skill=GetSpellInfo(keys[row[2]])or 'Profession'
 local required=entry.min>0 and ('Requires %s (%d)'):format(skill,entry.min)or ('Required %s skill unknown'):format(skill)
 GameTooltip:AddLine(required,1,1,1)
 GameTooltip:AddLine(acquire(row),1,.82,.35,true)
 if row[7]>0 and not trainerSeen[row[1]]then
  local binding=catalogueBindings[entry.plan]
  local label=binding=='bop'and ITEM_BIND_ON_PICKUP or binding=='boe'and ITEM_BIND_ON_EQUIP or 'Unknown'
  GameTooltip:AddLine('Recipe item binding: '..label,1,.82,.35,true)
 end
 local profit=recipeProfit(row)
 if profit then GameTooltip:AddLine(profit,1,1,1,true)end
 if #row>=11 then
  GameTooltip:AddLine(' ')
  GameTooltip:AddLine(REAGENTS or'Reagents',1,.82,.35)
  for i=10,#row,2 do
   local item,need=row[i],row[i+1]
   local name=GetItemInfo(item);waiting=waiting or not name
   local have=GetItemCount(item)or 0
   GameTooltip:AddDoubleLine(name or ('Item '..item),('%d / %d'):format(have,need),.9,.9,.9,1,have>=need and 1 or .4,have>=need and 1 or .4)
  end
 end
 GameTooltip:Show()
 if row[4]>0 then watchComparison(button,recipeTip,entry)end
 if waiting then
  if not tipWatcher then
   tipWatcher=CreateFrame('Frame')
   tipWatcher:SetScript('OnEvent',function(_,_,item,success)
    local owner=hoveredRecipe
    if not owner or not owner:IsVisible()or GameTooltip:GetOwner()~=owner then clearTip(owner);return end
    if success==false then return end
    local pending=owner.entry and owner.entry.recipe
    if not pending then return end
    if item==pending[4]then recipeTip(owner,owner.entry);return end
    for i=10,#pending,2 do
     if item==pending[i]then recipeTip(owner,owner.entry);return end
    end
   end)
  end
  tipWatcher:RegisterEvent('GET_ITEM_INFO_RECEIVED')
 elseif tipWatcher then tipWatcher:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
end

local function paintSourceIcon(button,source)
 if button.source==source then return end
 button.source=source
 if source then
  if not button.sourceIcon then
   button.sourceIcon=button:CreateTexture(nil,'ARTWORK')
   button.sourceIcon:SetSize(12,12);button.sourceIcon:SetPoint('LEFT',3,0)
  end
  button.sourceIcon:SetTexture(sourceIcons[source]);button.sourceIcon:Show()
  button.left:SetPoint('LEFT',20,0)
 else
  button.sourceIcon:Hide();button.left:SetPoint('LEFT',4,0)
 end
end

local function scanVisibleSources(list)
 list:SetScript('OnUpdate',nil);list.sourceScanQueued=nil
 -- Recycled rows may change between the scroll event and this update.
 local scanned=0
 for _,button in ipairs(list.rows)do
  local entry=button.entry
  local item=button:IsShown()and entry and entry.plan
  if item and catalogueBindings[item]==nil and not list.pendingSources[item]then
   if scanned==4 then
    list.sourceScanQueued=true;list:SetScript('OnUpdate',scanVisibleSources);break
   end
   scanned=scanned+1
   local _,link,_,_,_,class=GetItemInfo(item)
   if link and class then
    local binding
    if isRecipeClass(class)then _,binding=scanItemBinding(link)end
    catalogueBindings[item]=binding or false
    paintSourceIcon(button,binding or entry.source)
    if binding and hoveredRecipe==button and GameTooltip:GetOwner()==button then recipeTip(button,entry)end
   else
    list.pendingSources[item]=true;list:RegisterEvent('GET_ITEM_INFO_RECEIVED')
   end
  end
 end
end

local function queueSourceScan(list)
 if list.sourceScanQueued then return end
 list.sourceScanQueued=true;list:SetScript('OnUpdate',scanVisibleSources)
end

local function catalogueSourceIcons(list,pane)
 list.pendingSources={}
 function list:PaintSource(button,entry)
  local item=entry and entry.plan
  paintSourceIcon(button,catalogueBindings[item]or entry and entry.source)
  if item and catalogueBindings[item]==nil and not self.pendingSources[item]then
   queueSourceScan(self)
  end
 end
 list:SetScript('OnEvent',function(self,_,item,success)
  if success==false or not self.pendingSources[item]then return end
  self.pendingSources[item]=nil
  if not next(self.pendingSources)then self:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
  queueSourceScan(self)
 end)
 pane:HookScript('OnHide',function()
  list:SetScript('OnUpdate',nil);list.sourceScanQueued=nil
  list:UnregisterEvent('GET_ITEM_INFO_RECEIVED');list.pendingSources={}
  if hoveredRecipe and hoveredRecipe:GetParent()==list then clearTip(hoveredRecipe)end
 end)
end

local function scanLearned(known)
 for index=1,GetNumTradeSkills()do
  local _,kind=GetTradeSkillInfo(index)
  if kind~='header'then local id=selectedLink(index);if id then known[id]=true end end
 end
end
local function learnedRecipes(state)
 local known={}
 local name,rank,id=selection(state)
 local wasBusy=state.busy;state.busy=true
 local restore=openHeaders(state)
 scanLearned(known)
 closeHeaders(state,restore)
 restoreSelection(state,name,rank,id)
 state.busy=wasBusy
 return known
end

local function recipeList(state)
 local pane=state.pane
 if not pane or not pane:IsShown()or pane.building then return end
 local name,rank=GetTradeSkillLine()
 local key=skillKey(name)
 local source,reason=data()
 local recipes=key and source and source[key]
 if not recipes then
  local message
  if not source then
   message=reason=='DISABLED' and 'Enable Storm UI Profession Recipe Data in AddOns.'or'Restart WoW to load recipe data.'
  else message='No recipe catalogue for this profession.'end
  pane.list:Refresh({},message)
  return
 end
 pane.building=true
 if pane.key~=key or not pane.learned then pane.key=key;pane.learned=learnedRecipes(state)end
 local _,_,race=UnitRace('player')
 local _,_,class=UnitClass('player')
 local entries,groups={},{}
 for _,row in ipairs(recipes)do
  local spell,_,required,_,category,_,_,races,classes=unpack(row,1,9)
  if not (pane.learned[spell]or IsSpellKnown and IsSpellKnown(spell))
   and (races==0 or not race or bit.band(races,2^(race-1))~=0)
   and (classes==0 or not class or bit.band(classes,2^(class-1))~=0)then
   local label=GetSpellInfo(spell)
   local group=categories[category]or'Other'
   local minimum=trainerSeen[spell]or required
   if label and queryMatches(pane.query or'',label,group,tostring(minimum),acquire(row))then
    local list=groups[group]or{};groups[group]=list
    local item=row[7]
    -- The reference AH flag also covers unbound items. Use the live tooltip for binding.
    local plan=not trainerSeen[spell]and item>0 and planFor(item)==row and item or nil
    local source=(trainerSeen[spell]or row[6]%2==1)and 'trainer'or 'unknown'
    list[#list+1]={label=label,detail=minimum>0 and tostring(minimum)or'—',min=minimum,
     color=minimum>0 and minimum<=(rank or 0) and canLearn or locked,recipe=row,tip=recipeTip,plan=plan,source=source}
   end
  end
 end
 local order={};for group in pairs(groups)do order[#order+1]=group end;table.sort(order)
 for _,group in ipairs(order)do
  entries[#entries+1]={label=group,color=gold}
  local rows=groups[group]
  table.sort(rows,function(a,b)
   if a.min==b.min then return a.label<b.label end
   if a.min==0 then return false elseif b.min==0 then return true end
   return a.min<b.min
  end)
  for _,entry in ipairs(rows)do entries[#entries+1]=entry end
 end
 pane.list:Refresh(entries,pane.query==''and'No unlearned recipes in this catalogue.'or nil);pane.building=false
end

local function openCatalogue(state)
 local root=_G[state.frame]
 if not state.pane then
  local frame=CreateFrame('Frame',nil,root)
  state.pane=frame;frame.query='';frame:SetSize(303,430);frame:SetPoint('TOPLEFT',root,'TOPRIGHT',-31,-8)
  frame:SetClampedToScreen(true);frame:EnableMouse(true);frame:SetFrameLevel(root:GetFrameLevel()+12)
  E.CPA.SetPanelAppearance(frame,'window')
  local title=frame:CreateFontString(nil,'OVERLAY','GameFontNormal')
  title:SetPoint('TOPLEFT',14,-14);title:SetText('Unlearned recipes')
  local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-3,-3)
  close:SetScript('OnClick',function()frame:Hide()end)
  frame.search=newSearch(frame,'Search unlearned recipes',function(value)frame.query=value;frame.list:ResetScroll();recipeList(state)end)
  frame.search:SetPoint('TOPLEFT',14,-36);frame.search:SetWidth(185)
  local skill=frame:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  skill:SetPoint('TOPRIGHT',-25,-40);skill:SetText('Skill')
  frame.list=makeList(frame,false,true);frame.list:SetSize(279,357);frame.list:SetPoint('TOPLEFT',12,-62);frame.list:Show()
  catalogueSourceIcons(frame.list,frame)
  frame:Hide()
  frame:HookScript('OnHide',function(self)self.open=nil;self.search:ClearFocus()end)
  E.CPA.RegisterEscapeWindow(frame)
 end
 local frame=state.pane
 if frame:IsShown()and frame.open then frame:Hide();frame.open=nil
 else frame.open=true;frame.learned=nil;frame:Show();recipeList(state)end
end

local detailsMaxHeight=214
local detailsPadding=9
local productScanner
local function detailLine(frame,key,y,width,label)
 local row=frame[key]
 if not row then
  row=frame:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall');frame[key]=row
  row:SetJustifyH('LEFT');row:SetWordWrap(true)
 end
 row:ClearAllPoints();row:SetPoint('TOPLEFT',frame,'TOPLEFT',detailsPadding,-y);row:SetWidth(width)
 row:SetText(label);row:Show()
 local height=row.GetStringHeight and row:GetStringHeight()or row:GetHeight()
 return math.max(14,math.ceil(height)+2)
end
local function drawEstimate(frame,y,width,result)
 if not result then
  for _,key in ipairs({'marketCost','marketProfit','marketYield','marketBreakEven'})do if frame[key]then frame[key]:Hide()end end
  return 0
 end
 local top=y
 local cost,profit=costText(result),profitText(result)
 if cost then y=y+detailLine(frame,'marketCost',y,width,cost)
 elseif frame.marketCost then frame.marketCost:Hide()end
 if profit then y=y+detailLine(frame,'marketProfit',y,width,profit)
 elseif frame.marketProfit then frame.marketProfit:Hide()end
 if result.yield then
  y=y+detailLine(frame,'marketYield',y,width,('Yield %g · %s'):format(result.yield,result.cutText))
 elseif frame.marketYield then frame.marketYield:Hide()end
 if result.breakEven then
  y=y+detailLine(frame,'marketBreakEven',y,width,'Break-even / item '..coins(result.breakEven)
   ..(result.net and ''or ' before AH cut')..(result.limited and ' · Limited quotes'or ''))
 elseif frame.marketBreakEven then frame.marketBreakEven:Hide()end
 return y-top
end
local function drawDisenchant(frame,y,width,link)
 local D=E.Disenchant
 local result=link and D and D.Value and D.Value(link)
 local amount=result and (result.net or result.gross or result.knownValue or result.knownGross)
 if not amount then if frame.disenchant then frame.disenchant:Hide()end;return 0 end
 local partial=not result.net and not result.gross
 local label=partial and 'Priced disenchant materials' or 'Est. disenchant value'
 local fee=result.net or not result.gross and result.knownValue
 local basis=fee and 'AH net' or 'before cut'
 if fee and type(result.cutSource)=='string'and result.cutSource:lower():find('estimat',1,true)then basis='est. AH net'end
 return detailLine(frame,'disenchant',y,width,label..' / item '..coins(amount)..' · '..basis)
end
local function productTip(self)
 if not self.link then return end
 GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
 GameTooltip:SetHyperlink(self.link)
 itemPriceContext(self.link,'Makes',self.minMade,self.maxMade)
 GameTooltip:Show()
 watchComparison(self,productTip)
end
local function newProduct(parent)
 local frame=CreateFrame('Button',nil,parent)
 frame.stats={}
 frame:SetScript('OnEnter',productTip)
 frame:SetScript('OnLeave',clearTip)
 frame:SetScript('OnHide',clearTip)
 return frame
end
local function drawProduct(frame,link,maxLines)
 if not link or maxLines==0 then frame.link=nil;frame:Hide();return 0 end
 local pad=frame.statPadding or 0
 local width=frame:GetWidth()-2*pad
 if frame.link==link and frame.statWidth==width and frame.maxLines==maxLines then frame:Show();return frame.textHeight end
 if not productScanner then productScanner=CreateFrame('GameTooltip','StormUIProfessionProductScanner',UIParent,'GameTooltipTemplate')end
 productScanner:SetOwner(UIParent,'ANCHOR_NONE');productScanner:ClearLines();productScanner:SetHyperlink(link)
 local lines=math.min(maxLines or 40,productScanner:NumLines())
 local height=pad
 for i=1,lines do
  local row=frame.stats[i]
  if not row then
   row=frame:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall');frame.stats[i]=row
   row:SetJustifyH('LEFT')
  end
  local left=_G['StormUIProfessionProductScannerTextLeft'..i]
  local right=_G['StormUIProfessionProductScannerTextRight'..i]
  local text=left and left:GetText()or''
  local extra=right and right:IsShown()and right:GetText()
  row:SetWidth(width);row:SetWordWrap(maxLines==nil)
  row:ClearAllPoints();row:SetPoint('TOPLEFT',frame,'TOPLEFT',pad,-height)
  row:SetText(extra and text..'    '..extra or text)
  if left then row:SetTextColor(left:GetTextColor())end
  row:Show()
  height=height+math.max(12,not maxLines and row.GetStringHeight and math.ceil(row:GetStringHeight())+1 or 0)
  if pad>0 and i==1 then height=height+4 end
 end
 productScanner:Hide()
 for i=lines+1,#frame.stats do frame.stats[i]:Hide()end
 if lines==0 then frame.link=nil;frame:Hide();return 0 end
 height=height+pad
 local refresh=frame.link and frame.link~=link and GameTooltip.GetOwner and GameTooltip:GetOwner()==frame
 frame.link,frame.statWidth,frame.maxLines,frame.textHeight=link,width,maxLines,height
 frame:SetHeight(height);frame:Show()
 if refresh then GameTooltip:Hide();productTip(frame)end
 return height
end
local function newDetails()
 local frame=CreateFrame('Frame',nil,ClassTrainerFrame)
 local label=frame:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 frame:SetWidth(284);frame:SetPoint('TOPLEFT',ClassTrainerDetailScrollFrame,'TOPLEFT',6,-104)
 E.CPA.SetPanelAppearance(frame,'inset',.9)
 label:SetPoint('TOPLEFT',detailsPadding,-detailsPadding);label:SetText(REAGENTS or'Reagents')
 frame.reagents={};frame.product=newProduct(frame)
 return frame
end

local function displayDetails()
 local state=configs.trainer
 local frame=state.details
 state.detailItems=nil
 if not E.ModuleEnabled('interface')or not P.states.trainers.owned or not ClassTrainerFrame:IsVisible()
  or not (IsTradeskillTrainer and IsTradeskillTrainer())then
  if frame then frame:Hide()end
  return
 end
 local index=ClassTrainerFrame.selectedService
 local recipe,rank
 if index and index>0 then recipe,rank=trainerInfo(index)end
 if not recipe then if frame then frame:Hide()end;return end
 trainerSeen[recipe[1]]=rank or recipe[3]
 if not frame then frame=newDetails();state.details=frame end
 local count=(#recipe-9)/2
 local items={};state.detailItems=items
 if recipe[4]>0 then items[recipe[4]]=true end
 for i=1,count do
  local row=frame.reagents[i]
  if not row then
   row=CreateFrame('Button',nil,frame);frame.reagents[i]=row
   row:SetSize(130,27);row:SetPoint('TOPLEFT',detailsPadding+((i-1)%2)*136,-detailsPadding-18-math.floor((i-1)/2)*31)
   local icon=row:CreateTexture(nil,'ARTWORK');row.icon=icon;icon:SetSize(24,24);icon:SetPoint('LEFT')
   local border=row:CreateTexture(nil,'OVERLAY');border:SetAllPoints(icon)
   border:SetTexture([[Interface\Buttons\UI-Quickslot2]]);border:SetTexCoord(12/64,51/64,12/64,51/64)
   row.label=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
   row.label:SetPoint('LEFT',icon,'RIGHT',5,0);row.label:SetPoint('RIGHT',-2,0)
   row.label:SetJustifyH('LEFT');row.label:SetWordWrap(false)
   row:SetScript('OnEnter',function(button)
    GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
    local link=select(2,GetItemInfo(button.item))or 'item:'..button.item
    GameTooltip:SetHyperlink(link)
    itemPriceContext(link,'Need',button.needed)
    if button.price then GameTooltip:AddLine(quoteText(button.price),1,.82,.35,true)end
    GameTooltip:Show()
   end)
   row:SetScript('OnLeave',function()GameTooltip:Hide()end)
  end
  local item,needed=recipe[8+i*2],recipe[9+i*2]
  items[item]=true
  row.item,row.needed=item,needed
  local name=GetItemInfo(item)
  row.icon:SetTexture(GetItemIcon(item)or [[Interface\Icons\INV_Misc_QuestionMark]])
  local have=GetItemCount(item)or 0
  row.label:SetText(('%d/%d  %s'):format(have,needed,name or ('Item '..item)))
  row.label:SetTextColor(unpack(have>=needed and ordinary or locked));row:Show()
 end
 for i=count+1,#frame.reagents do frame.reagents[i]:Hide()end
 local offset=detailsPadding+22+math.ceil(count/2)*31
 local link=recipe[4]>0 and select(2,GetItemInfo(recipe[4]))
 local result
 if pricingEnabled()then
  local model,context=trainerRecipe(recipe),priceContext()
  result=estimate(model,context)
  for i=1,count do
   local item=itemRef(nil,frame.reagents[i].item)
   frame.reagents[i].price=materialQuote(context,item,recipe[9+i*2])
  end
 else
  for i=1,count do frame.reagents[i].price=nil end
 end
 offset=offset+drawEstimate(frame,offset,284-2*detailsPadding,result)
 offset=offset+drawDisenchant(frame,offset,284-2*detailsPadding,result and link)
 local product=frame.product
 product.minMade=E.ProfessionMinimumCraftYield and E.ProfessionMinimumCraftYield[recipe[1]]
 product.maxMade=E.ProfessionMaximumCraftYield and E.ProfessionMaximumCraftYield[recipe[1]]or trainerMaximumYield[recipe[1]]
 product:ClearAllPoints();product:SetPoint('TOPLEFT',frame,'TOPLEFT',detailsPadding,-offset)
 product:SetWidth(284-2*detailsPadding)
 local height=drawProduct(product,link,math.max(0,math.floor((detailsMaxHeight-offset-detailsPadding)/12)))
 frame:SetHeight(offset+height+detailsPadding)
 frame:Show()
end

local craft=configs.craft
local function craftingLink()
 local index=TradeSkillFrame and TradeSkillFrame.selectedSkill
 if not (index and index>0 and GetTradeSkillItemLink)then return end
 local link=GetTradeSkillItemLink(index)
 if type(link)=='string' and link:find('item:',1,true)then return link end
end
local refreshCraftIcon
local function watchCraftIcon(button)
 local link=craftingLink()
 if link and E.ModuleEnabled('interface')then
  local rack=E.ItemRackIntegration
  if rack and rack.IsItemComparisonModified and rack.IsItemComparisonModified()then
   if GameTooltip.GetItem and not select(2,GameTooltip:GetItem())then GameTooltip:SetHyperlink(link)end
   if GameTooltip_ShowCompareItem and not GameTooltip.comparing then GameTooltip_ShowCompareItem(GameTooltip,1)end
  end
  watchComparison(button,refreshCraftIcon)
 end
end
refreshCraftIcon=function(button)
 TradeSkillItem_OnEnter(button)
 watchCraftIcon(button)
end
local function craftHeight(height)
 local child=TradeSkillDetailScrollChildFrame
 local current=child:GetHeight()
 if current~=craft.appliedHeight then craft.baseHeight=current end
 local wanted=height and math.max(craft.baseHeight,height)or craft.baseHeight
 if wanted~=current then
  child:SetHeight(wanted)
  local scroll=TradeSkillDetailScrollFrame
  if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect()end
  if not height and scroll.SetVerticalScroll and scroll.GetVerticalScrollRange and scroll.GetVerticalScroll then
   scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(),scroll:GetVerticalScrollRange()))
  end
 end
 craft.appliedHeight=height and wanted or nil
end
local craftPreviewGap=8
local function positionCraftProduct(frame,child,count)
 local reagent=count>0 and 'TradeSkillReagent'..count
 -- The native name backdrop extends below its button. Keep the last row
 -- reserved even before the client has loaded the reagent name and icon.
 local anchor=reagent and (_G[reagent..'NameFrame'] or _G[reagent])or TradeSkillDescription or TradeSkillSkillIcon
 local x=6
 local bottom
 if anchor then
  local left,anchorLeft=child:GetLeft(),anchor:GetLeft()
  bottom=anchor:GetBottom()
  if not (left and anchorLeft and bottom)then frame:Hide();return end
  x=x+left-anchorLeft
 end
 local y=anchor and -craftPreviewGap or -61
 if frame.layoutAnchor~=anchor or frame.layoutX~=x then
  frame:ClearAllPoints()
  frame:SetPoint('TOPLEFT',anchor or child,anchor and 'BOTTOMLEFT'or 'TOPLEFT',x,y)
  frame.layoutAnchor,frame.layoutX=anchor,x
 end
 local top=child:GetTop()
 if top then
  craftHeight((bottom and math.max(0,top-bottom)+craftPreviewGap or -y)+frame:GetHeight()+6)
 end
 frame:Show()
end
local function settleCraftProduct(self)
 self:SetScript('OnUpdate',nil)
 local frame=craft.productPanel
 if frame and frame:IsShown()and TradeSkillFrame:IsVisible()then
  local count=GetTradeSkillNumReagents and GetTradeSkillNumReagents(TradeSkillFrame.selectedSkill)or 0
  positionCraftProduct(frame,TradeSkillDetailScrollChildFrame,count)
 end
end
local function requestedCrafts()
 local box=TradeSkillInputBox
 local value=box and box:IsVisible()and box:GetNumber()
 return value and math.max(1,math.floor(value))or 1
end
local function buyMissing()
 if not pricingEnabled()or not TradeSkillFrame:IsVisible()then return end
 local index=TradeSkillFrame.selectedSkill
 if not index or index<1 then return end
 local name,kind=GetTradeSkillInfo(index)
 if not name or kind=='header'then return end
 local recipe,context=craftRecipe(index,name),priceContext()
 local targets=shoppingItems(estimate(recipe,context),requestedCrafts(),context)
 local market=E.AuctionHouse
 if #targets>0 and market and market.OpenShoppingItems then
  local ok,reason=market.OpenShoppingItems(targets,name)
  if reason and UIErrorsFrame then UIErrorsFrame:AddMessage(reason,1,ok and .82 or .3,ok and .35 or .2)end
 end
end
local function materialsTip(row)
 local panel=row:GetParent()
 GameTooltip:SetOwner(row,'ANCHOR_LEFT');GameTooltip:ClearLines()
 GameTooltip:AddLine(panel.crafts==1 and 'Materials' or 'Materials · '..panel.crafts..' crafts',1,.82,.35)
 for i,material in ipairs(panel.result.materials)do
  local plan,quote=panel.plans[i],material.quote
  local stock=('%s / %s'):format(plan.carried or '–',plan.required or '–')
  pricePair(itemName(material.item),stock,plan.missing==0 and .53 or 1,plan.missing==0 and .92 or .74,.45)
  local parts={}
  if plan.mail>0 then parts[#parts+1]='Mail '..plan.mail end
  if plan.withdraw and plan.withdraw>0 then parts[#parts+1]='Withdraw '..plan.withdraw end
  local need=plan.buyAfterWithdrawal or plan.toBuy
  if need and need>0 then parts[#parts+1]=(quote.untradeable and 'Find 'or 'Buy ')..need end
  local price=quote.unit and ((quote.source=='Vendor'and 'Vendor buy'or quote.source or 'AH')..' '..coins(quote.unit)..' each')
  if price and plan.required and plan.required>1 then
   price=price..' · '..coins(quote.unit*plan.required)..' for '..plan.required
  end
  if price then parts[#parts+1]=price end
  if #parts>0 then GameTooltip:AddLine(table.concat(parts,'  ·  '),.72,.79,.88,true)end
 end
 if panel.result.missing>0 then
  GameTooltip:AddLine(('Missing prices · %d'):format(panel.result.missing),1,.76,.35)
 end
 if panel.blocked>0 then GameTooltip:AddLine('Some materials need another source.',1,.76,.35)end
 GameTooltip:Show()
end
local function drawCraftPricing(frame,y,width,result,context,link)
 local panel=frame.pricing
 if not result then if panel then panel:Hide()end;return 0 end
 if not panel then
  panel=CreateFrame('Frame',nil,frame);frame.pricing=panel
  E.CPA.SetPanelAppearance(panel,'inset',.9)
  panel.summary=CreateFrame('Button',nil,panel)
  panel.summary:SetScript('OnEnter',materialsTip)
  panel.summary:SetScript('OnLeave',clearTip);panel.summary:SetScript('OnHide',clearTip)
  panel.summary:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
  panel.shop=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
  panel.shop:SetText('Buy missing mats');panel.shop:SetScript('OnClick',buyMissing)
  panel.shop:SetScript('OnEnter',function(self)
   GameTooltip:SetOwner(self,'ANCHOR_TOP');GameTooltip:ClearLines()
   GameTooltip:AddLine('Save a shopping list for this recipe',1,.82,.35)
   GameTooltip:AddLine('Counts bags and mail. Withdraw bank materials first to reduce your shopping target.',.87,.90,.95,true)
   GameTooltip:Show()
  end)
  panel.shop:SetScript('OnLeave',clearTip);panel.shop:SetScript('OnHide',clearTip)
 end
 panel:ClearAllPoints();panel:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-y);panel:SetWidth(width+2*detailsPadding)
 local offset=detailsPadding
 local cost,profit=costText(result),profitText(result)
 if cost or profit then
  offset=offset+detailLine(panel,'estimate',offset,width,(cost or '')..(cost and profit and '   'or '')..(profit or ''))
 elseif panel.estimate then panel.estimate:Hide()end
 offset=offset+drawDisenchant(panel,offset,width,link)
 local crafts,plans=requestedCrafts(),{}
 local shopping,known,unknown,vendorCost,blocked=shoppingItems(result,crafts,context,plans)
 panel.crafts,panel.plans,panel.result,panel.blocked=crafts,plans,result,blocked
 local ready,banked,first,mailed=0,0,nil,0
 for i,plan in ipairs(plans)do
  if plan.missing==0 then ready=ready+1 end
  if plan.mail>0 then mailed=mailed+1 end
  if plan.withdraw and plan.withdraw>0 then
   banked=banked+1
   first=first or (plan.withdraw..'× '..itemName(result.materials[i].item))
  end
 end
 local hasShop=#shopping>0
 if #plans>0 then
  local row=panel.summary
  row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',0,-offset)
  local room=width-(hasShop and 130 or 0)
  local status=('Materials  %d/%d ready'):format(ready,#plans)
  if crafts>1 then status=status..' · '..crafts..' crafts'end
  local hh=detailLine(row,'headline',3,math.max(70,room),status)
  row.headline:SetTextColor(1,.82,.35)
  row:SetSize(math.max(70,room)+detailsPadding,math.max(20,hh+4));row:Show()
  if hasShop then
   panel.shop:ClearAllPoints()
   if room<90 then offset=offset+hh+4 end
   panel.shop:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-detailsPadding,-offset)
   panel.shop:SetSize(math.min(122,width),20);panel.shop:Show()
  else panel.shop:Hide()end
  offset=offset+math.max(20,hh+4)
 else panel.summary:Hide();panel.shop:Hide()end
 local actions={}
 if banked>0 then actions[#actions+1]='|cff9fd6ffBank|r '..(banked==1 and first or banked..' materials')end
 if mailed>0 then actions[#actions+1]='|cff9fd6ffMail|r '..mailed..(mailed==1 and ' material'or ' materials')end
 if vendorCost>0 then actions[#actions+1]='Vendor '..coins(vendorCost)end
 if hasShop and unknown==0 then actions[#actions+1]='AH '..coins(known)end
 if #actions>0 then offset=offset+detailLine(panel,'actions',offset+2,width,table.concat(actions,'   '))+2
 elseif panel.actions then panel.actions:Hide()end
 if offset==detailsPadding then panel:Hide();return 0 end
 panel:SetHeight(offset+detailsPadding);panel:Show()
 return panel:GetHeight()
end
local function displayCraftProduct()
 local child=TradeSkillDetailScrollChildFrame
 if not child then return end
 local visible=E.ModuleEnabled('interface') and TradeSkillFrame:IsVisible()
 local index=visible and TradeSkillFrame.selectedSkill
 local name,kind
 if index and index>0 then name,kind=GetTradeSkillInfo(index)end
 local recipe=name and kind~='header'and pricingEnabled()and craftRecipe(index,name)
 local link=visible and craftingLink()
 local id=link and tonumber(link:match('item:(%d+)'))
 local waiting=id and not GetItemInfo(id)
 craft.pendingProduct=waiting and id or nil
 if not recipe and (not link or waiting)then
  if craft.productPanel then craft.productPanel:Hide();craftHeight()end
  return
 end
 local count=GetTradeSkillNumReagents and GetTradeSkillNumReagents(index)or 0
 local frame=craft.productPanel
 if not frame then
  frame=CreateFrame('Frame',nil,child)
  frame.product=newProduct(frame);frame.product.statPadding=detailsPadding
  E.CPA.SetPanelAppearance(frame.product,'inset',.9)
  craft.productPanel=frame
 end
 local width=math.max(80,child:GetWidth()-12)
 if GetTradeSkillNumMade then frame.product.minMade,frame.product.maxMade=GetTradeSkillNumMade(index)end
 if frame:GetWidth()~=width then frame:SetWidth(width)end
 if frame.product:GetWidth()~=width then frame.product:SetWidth(width)end
 local result,context
 craft.detailPending=nil
 if recipe then
  context=priceContext()
  result=estimate(recipe,context)
  craft.detailPending=context.pending
 end
 local marketHeight=drawCraftPricing(frame,0,width-2*detailsPadding,result,context,not waiting and link)
 local gap=marketHeight>0 and 6 or 0
 if frame.marketHeight~=marketHeight then
  frame.product:ClearAllPoints();frame.product:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-marketHeight-gap)
  frame.marketHeight=marketHeight
 end
 local height=drawProduct(frame.product,not waiting and link)
 if height+marketHeight==0 then frame:Hide();craftHeight();return end
 frame:SetHeight(height+marketHeight+(height>0 and gap or 0))
 positionCraftProduct(frame,child,count)
 return true
end
local function updateCraftProduct()
 local positioned=displayCraftProduct()
 local events=craft.events
 if not events then return end
 local visible=TradeSkillFrame:IsVisible()and E.ModuleEnabled('interface')
 events:SetScript('OnUpdate',visible and positioned and settleCraftProduct or nil)
 if visible~=craft.listening then
  craft.listening=visible
  if visible then events:RegisterEvent('TRADE_SKILL_UPDATE')else events:UnregisterEvent('TRADE_SKILL_UPDATE')end
 end
 local pricing=visible and pricingEnabled()
 if pricing~=craft.listeningBags then
  craft.listeningBags=pricing
  if pricing then events:RegisterEvent('BAG_UPDATE')else events:UnregisterEvent('BAG_UPDATE')end
 end
 local waiting=visible and (pricing or craft.pendingProduct~=nil)
 if waiting~=craft.waiting then
  craft.waiting=waiting
  if waiting then events:RegisterEvent('GET_ITEM_INFO_RECEIVED')else events:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
 end
end

local function newPriceHeader(state,root)
 local frame=CreateFrame('Frame',nil,root)
 local function button(field,icon,help,x)
  local control=E.CreateToolbarButton(frame,icon,nil,23,18)
  control:SetPoint('RIGHT',frame,'RIGHT',x,0)
  control.sortHelp=help
  control:SetScript('OnClick',function()sortRecipes(state,field);frame:Update()end)
  control:SetScript('OnEnter',function(self)
   GameTooltip:SetOwner(self,'ANCHOR_TOP');GameTooltip:ClearLines()
   GameTooltip:AddLine(help,1,.82,.35,true)
   if field then
    local down=state.sort==field and state.descending
    GameTooltip:AddLine(state.sort==field and (down and 'Highest first · Click for lowest first' or 'Lowest first · Click for highest first') or 'Click again to reverse the order.',1,1,1,true)
   end
   GameTooltip:Show()
  end)
  control:SetScript('OnLeave',clearTip);control:SetScript('OnHide',clearTip)
  return control
 end
 local name=button(nil,'categories','Restore recipe categories',-52)
 local cost=button('cost','materials','Sort by estimated material cost',-26)
 local profit=button('profit','profit','Sort by estimated profit (* before AH cut)',0)
 function frame:Update()
  for _,control in ipairs({name,cost,profit})do control:UnlockHighlight()end
  local selected=state.sort=='profit'and profit or state.sort=='cost'and cost or name
  selected:LockHighlight()
 end
 return frame
end
local function manageNativeScrollbar(list,state)
 local saved
 list:HookScript('OnShow',function()
  local prefix=state.scroll..'ScrollBar'
  local bar=_G[prefix]
  if not bar or saved then return end
  saved={bar=bar,alpha=bar:GetAlpha(),mouse={}}
  bar:SetAlpha(0)
  for _,control in pairs({bar,_G[prefix..'ScrollUpButton'],_G[prefix..'ScrollDownButton']})do
   saved.mouse[control]=control:IsMouseEnabled()
   control:EnableMouse(false)
  end
 end)
 list:HookScript('OnHide',function()
  if not saved then return end
  saved.bar:SetAlpha(saved.alpha)
  for control,mouse in pairs(saved.mouse)do control:EnableMouse(mouse)end
  saved=nil
 end)
end
local function layout(state)
 if not state.box then return end
 local root=_G[state.frame];local list=_G[state.scroll];local craft=state==configs.craft
 local wide=P.states[craft and'professions'or'trainers'].owned
 state.box:ClearAllPoints()
 if craft then
  state.box:SetPoint('TOPRIGHT',TradeSkillFrameEditBox,'TOPRIGHT',0,1)
  state.box:SetFrameLevel(root:GetFrameLevel()+10)
 elseif wide then state.box:SetPoint('RIGHT',ClassTrainerFrameFilterDropDown,'LEFT',-41,-2)
 else state.box:SetPoint('TOPRIGHT',root,'TOPRIGHT',-127,-54)end
 local header=state.priceHeader
 local priceHeight=header and pricingEnabled()and not wide and 21 or 0
 if header then
  header:ClearAllPoints();header:SetPoint('TOPRIGHT',list,'TOPRIGHT',-3,wide and 20 or -1)
  header:SetSize(76,18);header:SetFrameLevel(root:GetFrameLevel()+8)
  header:Update()
  if pricingEnabled()then header:Show()else header:Hide()end
 end
 state.list:ClearAllPoints();state.list:SetPoint('TOPLEFT',list,'TOPLEFT',1,-1-priceHeight)
 state.list:SetSize(list:GetWidth(),math.max(1,list:GetHeight()-2-priceHeight))
 state.list:SetFrameLevel(root:GetFrameLevel()+7)
 if craft then
  state.open:ClearAllPoints()
  if wide then state.open:SetPoint('RIGHT',TradeSkillFrameCloseButton,'LEFT',-7,0)
  else state.open:SetPoint('TOPLEFT',root,'TOPRIGHT',-34,-27)end
 end
end

local watcher=CreateFrame('Frame')
local function watchTrainer()
 local state=configs.trainer
 local visible=state.details and state.details:IsVisible()and P.states.trainers.owned or false
 if visible==state.watching then return end
 state.watching=visible
 for _,event in ipairs({'BAG_UPDATE','TRAINER_UPDATE','GET_ITEM_INFO_RECEIVED'})do
  if visible then watcher:RegisterEvent(event)else watcher:UnregisterEvent(event)end
 end
end
watcher:SetScript('OnEvent',function(_,event,item,cached)
 local state=configs.trainer
 if event~='GET_ITEM_INFO_RECEIVED'or cached~=false and state.detailItems and state.detailItems[item]then
  scheduleRefresh(state)
 end
end)
local dirty,refreshDriver={},CreateFrame('Frame')
scheduleRefresh=function(state)
 local root=_G[state.frame]
 if not root or not root:IsVisible()then return end
 dirty[state]=true
 refreshDriver:SetScript('OnUpdate',function(self)
  self:SetScript('OnUpdate',nil)
  for owner in pairs(dirty)do
   dirty[owner]=nil
   if _G[owner.frame]:IsVisible()and not owner.busy then
    if owner==craft then
     updateSearch(owner);updateCraftProduct()
    else displayDetails();watchTrainer()end
   end
  end
 end)
end
local function marketChanged(state)
 state.marketDirty=true
 scheduleRefresh(state)
end
local function watchMarket(state,visible)
 local prices=visible and pricingEnabled()and E.MarketPrices or nil
 if prices==state.marketSubscription then return end
 local old=state.marketSubscription
 if old and old.Unsubscribe then old.Unsubscribe(state)end
 state.marketSubscription=prices
 if prices and prices.Subscribe then prices.Subscribe(state,marketChanged)end
end

local function prepare(state)
 local root=_G[state.frame]
 if not root or not _G[state.scroll]or not _G[state.info]or not _G[state.update]then return end
 local craft=state==configs.craft
 if not state.box then
  state.query='';state.list=makeList(root,craft)
  state.box=newSearch(root,craft and'Search recipes'or'Search training',function(value)setQuery(state,value)end)
  if craft then
   manageNativeScrollbar(state.list,state)
   if TradeSkillFrameEditBox then
    TradeSkillFrameEditBox:HookScript('OnShow',function(box)if enabled(state)then box:Hide()end end)
   end
   state.priceHeader=newPriceHeader(state,root)
   local open=CreateFrame('Button',nil,root,'UIPanelButtonTemplate')
   state.open=open;open:SetSize(144,20);open:SetText('Unlearned recipes')
   open:SetScript('OnClick',function()openCatalogue(state)end)
  end
  hooksecurefunc(state.update,function()
   if state.busy or not root:IsVisible()then return end
   if craft then
    if enabled(state)and TradeSkillFrameEditBox then TradeSkillFrameEditBox:Hide()end
    state.learnedEntries=nil;scheduleRefresh(state)
   elseif enabled(state)then updateSearch(state)end
  end)
  if not craft then hooksecurefunc(state.select,function()
   if not state.busy then displayDetails();watchTrainer()end
  end)end
  if craft then
   hooksecurefunc(state.select,function()if not state.busy then scheduleRefresh(state)end end)
   if TradeSkillInputBox then TradeSkillInputBox:HookScript('OnTextChanged',function()
    if pricingEnabled() then scheduleRefresh(state)end
   end)end
   if TradeSkillSkillIcon and TradeSkillItem_OnEnter then TradeSkillSkillIcon:HookScript('OnEnter',watchCraftIcon)end
  end
  root:HookScript('OnShow',function()B.Apply();if not craft then markTrainerRows();displayDetails();watchTrainer()end end)
  root:HookScript('OnHide',function()
   watchMarket(state,false)
   dirty[state]=nil
   state.sort=nil;state.learnedEntries=nil;state.list:ResetScroll()
   state.box:SetText('');state.box:ClearFocus()
   updateExpandedRows(state)
   state.list:Hide()
   if state.pane then state.pane:Hide();state.pane.open=nil end
   if state.details then state.details:Hide();watchTrainer()end
   if craft then updateCraftProduct();inventory.Apply()end
  end)
  if craft then
   local events=CreateFrame('Frame',nil,root);state.events=events
   events:SetScript('OnEvent',function(_,event,item,cached)
    if event=='GET_ITEM_INFO_RECEIVED'then
     if cached~=false then
      if state.listPending and state.listPending[item]then state.learnedEntries=nil;scheduleRefresh(state)
      elseif item==state.pendingProduct or state.detailPending and state.detailPending[item]then scheduleRefresh(state)end
     end
     return
    end
    if not root:IsVisible()or state.busy then return end
    if event=='BAG_UPDATE'then scheduleRefresh(state);return end
    state.learnedEntries=nil;scheduleRefresh(state)
    if state.pane and state.pane:IsVisible()and not(state.busy or state.pane.building)then
     if state.pane.learned then scanLearned(state.pane.learned)end
     recipeList(state)
    end
   end)
  end
 end
end

local merchantEvents={'BAG_UPDATE','SKILL_LINES_CHANGED','SPELLS_CHANGED'}
local driver=CreateFrame('Frame')
local merchantOpen=false
local merchantStock,merchantPending,merchantIncomplete
local function merchantShopVisible()
 return merchantOpen and MerchantFrame and MerchantFrame:IsVisible()
  and MerchantFrame.selectedTab~=2 and catalogueEnabled()
end

local function merchantRecipeTip(button,entry)
 if GetMerchantItemLink(entry.index)~=entry.link then clearTip(button);return end
 hoveredRecipe=button
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 GameTooltip:ClearLines()
 if GameTooltip.SetMerchantItem then GameTooltip:SetMerchantItem(entry.index)
 else GameTooltip:SetHyperlink(entry.link)end
 if GameTooltip:NumLines()==0 then GameTooltip:AddLine(entry.label,1,.82,.35)end
 if detailsHeld()and not GameTooltip.stormRecipeStatus then statusLine(GameTooltip,entry.status,entry.plan)end
 GameTooltip:Show()
end

local function filterMerchantRecipes(pane)
 local matches={}
 for _,entry in ipairs(pane.stock or {})do
  if (not pane.mine:GetChecked()or entry.mine)and queryMatches(pane.query,entry.label,entry.skill,entry.status.label)then
   matches[#matches+1]=entry
  end
 end
 local message=(merchantIncomplete or merchantPending)and 'Waiting for merchant item data…'or 'No matching recipes.'
 pane.list:Refresh(matches,message)
end
local function refreshMerchantRecipes(pane)
 if not pane:IsVisible()then return end
 pane:SetScript('OnUpdate',nil)
 if not E.ProfessionRecipes then data()end
 local entries,ranks={},playerProfessions()
 for _,recipe in ipairs(merchantStock)do
  local row=planFor(recipe.item)
  local skill=row and professionName(row[2])or ''
  local status=recipeStatus(row,recipe.item,ranks)
  entries[#entries+1]={label=recipe.label,detail=status.mark,markColor=status.color,color=ordinary,
   skill=skill,mine=row and ranks[row[2]],index=recipe.index,status=status,plan=row,link=recipe.link,tip=merchantRecipeTip}
 end
 pane.stock=entries
 filterMerchantRecipes(pane)
end

local function openMerchantRecipes()
 if not merchantShopVisible()or not merchantButton:IsVisible()or not merchantStock then return end
 if not merchantPane then
  local pane=CreateFrame('Frame',nil,MerchantFrame)
  merchantPane=pane;pane.query=''
  pane:SetSize(303,294);pane:SetPoint('TOPLEFT',MerchantFrame,'TOPRIGHT',-16,-42)
  pane:SetClampedToScreen(true);pane:EnableMouse(true);pane:SetFrameLevel(MerchantFrame:GetFrameLevel()+12)
  E.CPA.SetPanelAppearance(pane,'window')
  local title=pane:CreateFontString(nil,'OVERLAY','GameFontNormal')
  title:SetPoint('TOPLEFT',14,-14);title:SetText('Vendor recipes')
  local close=CreateFrame('Button',nil,pane,'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT',-3,-3);close:SetScript('OnClick',function()pane:Hide()end)
  pane.search=newSearch(pane,'Recipe or profession',function(query)
   pane.query=query;pane.list:ResetScroll();filterMerchantRecipes(pane)
  end)
  pane.search:SetPoint('TOPLEFT',14,-34);pane.search:SetWidth(151)
  pane.mine=CreateFrame('CheckButton',nil,pane,'UICheckButtonTemplate')
  pane.mine:SetSize(22,22);pane.mine:SetPoint('LEFT',pane.search,'RIGHT',7,0)
  local filter=pane:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  filter:SetPoint('LEFT',pane.mine,'RIGHT',1,0);filter:SetText('My professions')
  pane.mine:SetHitRectInsets(0,-filter:GetStringWidth(),0,0)
  pane.mine:SetScript('OnClick',function()pane.list:ResetScroll();filterMerchantRecipes(pane)end)
  local legend=pane:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  legend:SetPoint('BOTTOMLEFT',14,11);legend:SetPoint('BOTTOMRIGHT',-14,11)
  legend:SetJustifyH('LEFT')
  legend:SetText('[L] Learned  [O] Already owned  [M] Missing\n[S] Insufficient skill  [?] Status unknown')
  pane.list=makeList(pane,false,true);pane.list:SetSize(279,192);pane.list:SetPoint('TOPLEFT',12,-58);pane.list:Show()
  function pane:RefreshSoon()
   self:SetScript('OnUpdate',refreshMerchantRecipes)
  end
  pane:SetScript('OnEvent',pane.RefreshSoon)
  pane:SetScript('OnHide',function(self)
   for _,event in ipairs(merchantEvents)do self:UnregisterEvent(event)end
   self:SetScript('OnUpdate',nil);self.search:ClearFocus();self.stock=nil
  end)
  E.CPA.RegisterEscapeWindow(pane)
  pane:Hide()
 end
 if merchantPane:IsShown()then merchantPane:Hide();return end
 merchantPane:Show()
 refreshMerchantRecipes(merchantPane)
 for _,event in ipairs(merchantEvents)do merchantPane:RegisterEvent(event)end
end

local function hideMerchantRecipes()
 if merchantPane then merchantPane:Hide()end
 if merchantButton then merchantButton:Hide()end
end

local function stopMerchantRecipes()
 driver:SetScript('OnUpdate',nil)
 driver:UnregisterEvent('MERCHANT_UPDATE')
 driver:UnregisterEvent('GET_ITEM_INFO_RECEIVED')
 merchantStock,merchantPending,merchantIncomplete=nil,nil,nil
 hideMerchantRecipes()
end

local function scanMerchantRecipes()
 driver:SetScript('OnUpdate',nil)
 if not merchantShopVisible()then stopMerchantRecipes();return end
 local recipes,pending,incomplete={}
 for index=1,GetMerchantNumItems()or 0 do
  local link=GetMerchantItemLink(index)
  local item=link and tonumber(link:match('item:(%d+)'))
  -- A missing link gives us no item ID to match against cache events.
  if not link then incomplete=true
  elseif item then
   -- A catalogue ID can refer to different stock on a custom realm.
   -- Wait for the live class before revealing the merchant control.
   local recipe,class=isRecipeItem(link)
   if recipe then
    local name,_,_,_,stock=GetMerchantItemInfo(index)
    local label=name or link:match('%[([^%]]+)%]')or ('Item %d'):format(item)
    if stock==0 then label=label..' (sold out)'end
    recipes[#recipes+1]={item=item,index=index,link=link,label=label}
   elseif not class then
    pending=pending or {};pending[item]=true
   end
  end
 end
 merchantStock,merchantPending,merchantIncomplete=recipes,pending,incomplete
 if pending or incomplete then driver:RegisterEvent('GET_ITEM_INFO_RECEIVED')
 else driver:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
 if #recipes==0 then hideMerchantRecipes();return end
 if not merchantButton then
  merchantButton=CreateFrame('Button',nil,MerchantFrame,'UIPanelButtonTemplate')
  -- Share the merchant's inset toolbar with the 104-wide Review junk
  -- control. Only the explicitly opened catalogue belongs outside the frame.
  merchantButton:SetSize(112,22)
  if MerchantFrameCloseButton then
   merchantButton:SetPoint('TOPRIGHT',MerchantFrameCloseButton,'BOTTOMRIGHT',-122,-5)
  else
   merchantButton:SetPoint('TOPRIGHT',MerchantFrame,'TOPRIGHT',-152,-45)
  end
  merchantButton:SetText('Vendor recipes')
  merchantButton:SetScript('OnClick',openMerchantRecipes)
 end
 merchantButton:Show()
 if merchantPane and merchantPane:IsVisible()then refreshMerchantRecipes(merchantPane)end
end

local function applyMerchantRecipes()
 if merchantShopVisible()
  and GetMerchantNumItems and GetMerchantItemLink and GetMerchantItemInfo then
  driver:RegisterEvent('MERCHANT_UPDATE')
  driver:SetScript('OnUpdate',scanMerchantRecipes)
 else
  stopMerchantRecipes()
  if merchantOpen and MerchantFrame and MerchantFrame.selectedTab==2 and catalogueEnabled()then
   driver:RegisterEvent('MERCHANT_UPDATE')
  end
 end
end

local function closeMerchant()
 merchantOpen=false
 stopMerchantRecipes()
end

function B.Apply()
 inventory.Apply()
 applyMerchantRecipes()
 for _,state in pairs(configs)do
  local catalogue=state==configs.craft and catalogueEnabled()
  if enabled(state)or catalogue or state==configs.craft and E.ModuleEnabled('interface')
   or state==configs.trainer and P.states.trainers.owned then prepare(state)end
  if state.box then
   local active=enabled(state)
   local pricing=state==craft and pricingEnabled()
   if active or catalogue or state==craft then layout(state)end
   if not pricing and state.sort then state.sort=nil;updateExpandedRows(state)end
   if active then state.box:Show()
   else state.box:SetText('');state.box:Hide();state.list:Hide()end
   watchMarket(state,_G[state.frame]:IsVisible()and
    (state==craft or P.states.trainers.owned and IsTradeskillTrainer and IsTradeskillTrainer()))
   if state==configs.craft then
    state.learnedEntries=nil
    updateSearch(state)
    updateCraftProduct()
    if active then
     if TradeSkillFrameEditBox then TradeSkillFrameEditBox:Hide()end
    elseif TradeSkillFrame:IsShown()then TradeSkillFrame_Update()end
    if catalogue then state.open:Show()
    else if state.pane then state.pane:Hide();state.pane.open=nil end;state.open:Hide()end
   else
    displayDetails();watchTrainer()
   end
  end
 end
end

local I=E.Interface
local reset=I.ResetProfessions
if reset then
 I.ResetProfessions=function(...)
  local settings=E.Settings('interface')
   settings.professionPricing=true
  return reset(...)
 end
end
local schema=E.CPA.schemas and E.CPA.schemas.interface
if schema then
 for _,section in ipairs(schema.sections)do
  if section.id=='professions'then
   for _,field in ipairs(section.fields)do
    if field.key=='professionRecipes'then
     field.tooltip=field.tooltip..' Hold Alt to see recipe status in bags, banks, vendor stock, and auctions.'
     break
    end
   end
   table.insert(section.fields,#section.fields,{key='professionPricing',type='toggle',default=true,
    label='Recipe pricing',tooltip='Shows material costs, estimated profit, and a shopping list for missing recipe materials.'})
   table.insert(section.fields,#section.fields,{key='inventoryHistory',type='toggle',default=true,
     label='Inventory history',tooltip='Record bags and visited banks for each character. Use character search or hold Alt over an item for saved counts on this realm. Turning this off pauses recording and hides saved counts.'})
   break
  end
 end
end
local prior=P.ApplySettings
if E.CPA.Set and hooksecurefunc then
 hooksecurefunc(E.CPA,'Set',function(module,key)
  if module=='interface'and (key=='inventoryHistory'or key=='enabled')then inventory.Apply()end
 end)
end
P.ApplySettings=function(...)
 prior(...)
 if InCombatLockdown()then inventory.Apply()else B.Apply()end
end
if MerchantFrame and MerchantFrame.HookScript then
 -- Showing the frame alone is not evidence of a new merchant visit.
 MerchantFrame:HookScript('OnShow',applyMerchantRecipes)
 MerchantFrame:HookScript('OnHide',closeMerchant)
 if MerchantFrame_Update and hooksecurefunc then
  local lastTab
  hooksecurefunc('MerchantFrame_Update',function()
   if lastTab~=MerchantFrame.selectedTab then
    lastTab=MerchantFrame.selectedTab
    if merchantOpen then applyMerchantRecipes()end
   end
  end)
 end
end
driver:RegisterEvent('ADDON_LOADED')
driver:RegisterEvent('MERCHANT_SHOW')
driver:RegisterEvent('MERCHANT_CLOSED')
driver:RegisterEvent('SKILL_LINES_CHANGED')
driver:RegisterEvent('SPELLS_CHANGED')
driver:SetScript('OnEvent',function(_,event,name,success)
 if event=='SKILL_LINES_CHANGED'or event=='SPELLS_CHANGED'then
  if next(nativeLearned)then nativeLearned={}end
 elseif event=='MERCHANT_SHOW'then
  stopMerchantRecipes()
  merchantOpen=true;applyMerchantRecipes()
 elseif event=='MERCHANT_CLOSED'then closeMerchant()
 elseif event=='MERCHANT_UPDATE'then applyMerchantRecipes()
 elseif event=='GET_ITEM_INFO_RECEIVED'then
  if success~=false and (merchantIncomplete or merchantPending and merchantPending[name])then
   driver:SetScript('OnUpdate',scanMerchantRecipes)
  end
 elseif name=='StormUIProfessionData'then applyMerchantRecipes()
 elseif name=='Blizzard_TradeSkillUI'or name=='Blizzard_TrainerUI'then B.Apply()end
end)
end
