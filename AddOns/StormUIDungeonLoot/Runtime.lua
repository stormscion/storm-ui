-- Dungeon loot is loaded with the first opened loot panel.
do
local E=EpochModsStormscion
local C=E.CPA
local R={}
E.DungeonLoot=R
local labels={'Weapons','Armor','Accessories','Other','Quest Items'}
local categorySearch={'weapon','armor armour','accessory accessories','other misc','quest item'}
local modes={'N','H','R','RH','RX','L','LH','LX','X'}
local modeText={N='Normal',H='Heroic',R='10-player',RH='10-player Heroic',RX='10-player Hard Mode',
 L='25-player',LH='25-player Heroic',LX='25-player Hard Mode',X='Hard Mode'}
local wings={
 scarletmonastery={'Graveyard','Library','Armory','Cathedral'},
 diremaul={'Gordok Commons','Capital Gardens','Capital Gardens','Capital Gardens','Warpwood Quarter','Warpwood Quarter'},
 blackrockspire={'Lower Blackrock Spire','Upper Blackrock Spire'},
 icecrowncitadel={'Lower Spire','Upper Spire','The Frozen Throne'},
}
local white=[[Interface\Buttons\WHITE8X8]]
local iconPath=[[Interface\Icons\]]
local panel,shade,itemTip
local questInset,questHeight,detailWidth,detailHeight=12,0,0,0
local iconSize,step,resultHeight=29,34,35
local backdrop={bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
 edgeSize=12,insets={top=3,bottom=3,left=3,right=3}}

local function decode(data)
 local boss
 local result={bosses={},available={},variants={}}
 local side=UnitFactionGroup and UnitFactionGroup('player')
 side=side=='Alliance'and 'A'or side=='Horde'and 'H'or ''
 for line in data:gmatch('[^\n]+')do
  local name,wing=line:match('^%^([^|]+)|(.*)$')
  if name then
   boss={name=name,wing=wing,items={}}
   result.bosses[#result.bosses+1]=boss
  elseif boss then
   local mode,faction,id,quality,category,order,title,icon,rate,tags=
    line:match('^([A-Z]+)|([AH]?)|(%d+)|(%d+)|(%d+)|(%d+)|([^|]+)|([^|]+)|([^|]*)|?(.*)$')
   if modeText[mode] and (faction==''or faction==side)then
    local list=boss.items[mode]
    if not list then list={};boss.items[mode]=list end
    local entry={id=tonumber(id),quality=tonumber(quality),category=tonumber(category),order=tonumber(order),
     name=title,icon=icon,rate=rate~=''and rate or nil,tags=tags}
    list[#list+1]=entry
    result.available[mode]=true
   end
  end
 end
 for _,mode in ipairs(modes)do if result.available[mode]then result.variants[#result.variants+1]=mode end end
 return result
end

local function sortItem(a,b)
 if a.category~=b.category then return a.category<b.category end
 if a.order~=b.order then return a.order<b.order end
 if a.name~=b.name then return a.name<b.name end
 return a.id<b.id
end

local function requestedMode(context)
 local heroic=context.difficulty==2 and context.kind=='party' or context.kind=='raid'and(context.difficulty or 0)>=3
 if context.kind=='raid'and (context.players==10 or context.players==25 or context.difficulty)then
  local large=context.players==25 or context.players~=10 and (context.difficulty==2 or context.difficulty==4)
  return (large and 'L'or 'R')..(heroic and 'H'or '')
 end
 return heroic and'H'or'N'
end
local function availableMode(data,context)
 local mode=requestedMode(context)
 if data.available[mode]then return mode end
 local fallback=mode:sub(1,1)
 if data.available[fallback]then return fallback end
 return data.variants[1]
end
local function bossVariant(boss,mode)
 local items=boss.items[mode]
 -- The Ulduar hard-mode entries add to the normal encounter loot.
 if mode and (mode=='RX'or mode=='LX')then
  local normal=boss.items[mode:sub(1,1)]
  if items and normal then
   local combined,seen={},{}
   for _,list in ipairs({items,normal})do
    for _,item in ipairs(list)do
     local id=item.id>0 and item.id or item.name
     if not seen[id]then seen[id]=true;combined[#combined+1]=item end
    end
   end
   return combined
  end
  return items or normal
 end
 return items
end
local function searchIndex(view)
 local entries={}
 for _,boss in ipairs(view.bosses)do
  for _,item in ipairs(bossVariant(boss,view.mode))do
   local terms={}
   local description=table.concat({item.name,categorySearch[item.category],item.tags or '',boss.name,boss.wing,
    item.id>0 and tostring(item.id)or ''},' ')
   for word in description:lower():gmatch('%w+')do terms[word]=true end
   entries[#entries+1]={item=item,boss=boss,terms=terms,order=#entries+1}
  end
 end
 return entries
end
local function matchScore(word,query)
 local first=word:find(query,1,true)
 if first then return first==1 and 80 or 60 end
 if #query>=#word then return 0 end
 local start,at=nil,0
 for i=1,#query do
  at=word:find(query:sub(i,i),at+1,true)
  if not at then return 0 end
  start=start or at
 end
 return math.max(1,35-start-(at-start+1-#query)*3)
end
local function search(view)
 if not view.searchIndex then view.searchIndex=searchIndex(view)end
 local terms,matches={},{}
 for token in view.query:gmatch('%w+')do terms[#terms+1]=token end
 for _,entry in ipairs(view.searchIndex)do
  local score=0
  for _,query in ipairs(terms)do
   local best=entry.terms[query]and 100 or 0
   if best==0 then
    for word in pairs(entry.terms)do best=math.max(best,matchScore(word,query))end
   end
   if best==0 then score=0;break end
   score=score+best
  end
  if score>0 then entry.score=score;matches[#matches+1]=entry end
 end
 table.sort(matches,function(a,b)
  if a.score~=b.score then return a.score>b.score end
  if a.item~=b.item then
   if sortItem(a.item,b.item)then return true end
   if sortItem(b.item,a.item)then return false end
  end
  return a.order<b.order
 end)
 return matches
end
local function setVariant(view,mode)
 view.mode=mode
 view.searchIndex,view.matches,view.offset=nil,nil,0
 local previous=view.bosses and view.bosses[view.boss]
 local wing=wings[view.context.key]
 wing=wing and wing[view.context.floor]
 view.bosses={}
 local kept,preferred
 for _,boss in ipairs(view.data.bosses)do
  local items=bossVariant(boss,mode)
  if items and #items>0 then
   view.bosses[#view.bosses+1]=boss
   if boss==previous then kept=#view.bosses end
   if not preferred and boss.wing==wing then preferred=#view.bosses end
  end
 end
 view.boss=kept or preferred or 1
 view.page=1
end
local function pagesFor(items,cols,budget)
 local page={height=0,rows={}}
 local pages={page}
 local previous,first=0,1
 while first<=#items do
  local category=items[first].category
  local heading=category~=previous
  if page.height+step+(heading and 20 or 0)>budget and #page.rows>0 then
   page={height=0,rows={}};pages[#pages+1]=page;heading=true
  end
  if heading then
   page.rows[#page.rows+1]={y=page.height,category=category}
   page.height=page.height+20
  end
  local last=first
  while last<#items and last-first+1<cols and items[last+1].category==category do last=last+1 end
  page.rows[#page.rows+1]={y=page.height,first=first,last=last}
  page.height=page.height+step
  previous,first=category,last+1
 end
 return pages
end
local function bossLayout(view,boss,cols,budget)
 local layout=view.bossLayout
 if not layout or layout.boss~=boss or layout.mode~=view.mode or layout.cols~=cols or layout.budget~=budget then
  local items=boss and bossVariant(boss,view.mode)or {}
  table.sort(items,sortItem)
  layout={boss=boss,mode=view.mode,cols=cols,budget=budget,items=items,pages=pagesFor(items,cols,budget)}
  view.bossLayout=layout
 end
 return layout.items,layout.pages
end

local function hideTooltip(slot)
 if itemTip and itemTip:IsOwned(slot)then itemTip:Hide()end
end
local function dropText(rate)
 if not rate then return end
 local less=rate:sub(1,1)=='<'
 local chance=tonumber(less and rate:sub(2)or rate)
 if not chance then return end
 if less or chance>0 and chance<.5 then return ('<%d%% drop chance'):format(math.max(1,math.ceil(chance)))end
 return ('%d%% drop chance'):format(math.floor(chance+.5))
end
local function cachedItem(item)
 if item.id>0 and GetItemInfo then return GetItemInfo(item.id)end
end
local function slotTexture(slot,quality,icon,link)
 local item=slot.item
 local r,g,b=GetItemQualityColor(quality or item.quality)
 slot.rim:SetVertexColor(r,g,b)
 slot.icon:SetTexture(icon or iconPath..item.icon)
 if E.PaintGearUpgrade then E.PaintGearUpgrade(slot,link,slot.icon)end
end
local function cachedSlotTexture(slot)
 local _,link,quality,_,_,_,_,_,_,icon=cachedItem(slot.item)
 slotTexture(slot,quality,icon,link)
end
local function stopTooltipWait(tip)
 if not tip.waitSlot then return end
 tip.waitSlot,tip.waitItem=nil,nil
 tip:SetScript('OnUpdate',nil)
end
local function paintItemTooltip(slot,link,request)
 local item=slot.item
 itemTip:ClearLines()
 local loaded=link and pcall(itemTip.SetHyperlink,itemTip,link)
 loaded=loaded and itemTip:NumLines()>0
 if not loaded then
  if request and not link and item.id>0 then pcall(itemTip.SetHyperlink,itemTip,'item:'..item.id)end
  itemTip:ClearLines()
  local r,g,b=GetItemQualityColor(item.quality)
  itemTip:SetText(item.name,r,g,b)
  itemTip:AddLine(labels[item.category],.78,.80,.84)
 end
 if slot.source then itemTip:AddLine(slot.source,.78,.80,.84)end
 local chance=dropText(item.rate)
 if chance then itemTip:AddLine(chance,.90,.79,.49)end
 local rack=E.GearRack
 if loaded and rack and rack.AppendItemComparison then rack.AppendItemComparison(itemTip,link)end
 itemTip:Show()
 return loaded
end
local function refreshItemTooltip(id)
 local slot=itemTip.waitSlot
 if not slot then return end
 local item=itemTip.waitItem
 if slot.item~=item or not slot:IsVisible()or not itemTip:IsOwned(slot)then
  stopTooltipWait(itemTip)
  return
 end
 if id and id~=item.id then return end
 local _,link,quality,_,_,_,_,_,_,icon=cachedItem(item)
 if link and paintItemTooltip(slot,link)then
  slotTexture(slot,quality,icon,link)
  stopTooltipWait(itemTip)
 end
end
local function tickItemTooltip(tip,elapsed)
 tip.waitNext=tip.waitNext-elapsed
 if tip.waitNext>0 then return end
 refreshItemTooltip()
 if tip.waitSlot then
  -- On older clients the hover may need to wait for the cache directly.
  tip.waitStep=math.min(1,tip.waitStep*2)
  tip.waitNext=tip.waitStep
 end
end
local function showTooltip(slot)
 local item=slot.item
 if not item or not itemTip then return end
 stopTooltipWait(itemTip)
 local _,link,quality,_,_,_,_,_,_,icon=cachedItem(item)
 itemTip:SetOwner(slot,slot.source and 'ANCHOR_LEFT'or 'ANCHOR_RIGHT')
 if link then slotTexture(slot,quality,icon,link)end
 if paintItemTooltip(slot,link,true)or item.id<=0 or not GetItemInfo then return end
 itemTip.waitSlot,itemTip.waitItem=slot,item
 itemTip.waitStep,itemTip.waitNext=.2,.2
 itemTip:SetScript('OnUpdate',tickItemTooltip)
end
local function itemSlot(view)
 local slot=CreateFrame('Button',nil,view)
 slot:EnableMouse(true);slot:SetSize(iconSize,iconSize)
 slot.rim=slot:CreateTexture(nil,'BORDER');slot.rim:SetPoint('LEFT',slot,'LEFT',0,0);slot.rim:SetSize(iconSize,iconSize);slot.rim:SetTexture(white)
 slot.icon=slot:CreateTexture(nil,'ARTWORK')
 slot.icon:SetPoint('CENTER',slot.rim,'CENTER');slot.icon:SetSize(iconSize-2,iconSize-2)
 slot.icon:SetTexCoord(.07,.93,.07,.93)
 slot:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]],'ADD')
 slot:SetScript('OnEnter',function(self)showTooltip(self)end)
 slot:SetScript('OnLeave',hideTooltip);slot:SetScript('OnHide',hideTooltip)
 slot:SetScript('OnClick',function(self)
  if not self.item or not HandleModifiedItemClick then return end
  local _,link=cachedItem(self.item)
  if link then HandleModifiedItemClick(link)end
 end)
 return slot
end

local function text(parent,size,flags)
 local field=parent:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 C.Font(field,size,flags or'OUTLINE')
 field:SetJustifyH('LEFT')
 return field
end
local function btn(parent,title,width,callback)
 local button=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
 button:SetSize(width,20);button:SetText(title);button:SetScript('OnClick',callback)
 return button
end

local function hideSlot(slot)
 hideTooltip(slot)
 slot:Hide();slot.item,slot.source=nil,nil
end
local function setSlot(slot,item,boss,fromSearchInput)
 local changed=slot.item~=item or slot.source~=boss
 slot.item,slot.source=item,boss
 if changed or not slot:IsShown()then
  -- The data pack supplies the result art while a query is being edited.
  if fromSearchInput then slotTexture(slot)else cachedSlotTexture(slot)end
  slot:Show()
 end
 if changed and itemTip:IsOwned(slot)then
  if not fromSearchInput and slot:IsMouseOver()then showTooltip(slot)else hideTooltip(slot)end
 end
end

local function paintResults(view,fromSearchInput)
 local list=view.results
 if not list or not list:IsShown()then return end
 local visible,maximum=list.visible,list.maximum
 local offset=math.min(view.offset,maximum)
 for i=1,visible do
  local match=view.matches[offset+i]
  local row=list.rows[i]
  if match then
   if not row then
    row=itemSlot(list);list.rows[i]=row
    row:SetHeight(resultHeight)
    row:SetPoint('TOPLEFT',list,'TOPLEFT',0,-(i-1)*resultHeight)
    row:SetPoint('TOPRIGHT',list,'TOPRIGHT',-18,-(i-1)*resultHeight)
    row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
    row.name=text(row,11);row.name:SetPoint('TOPLEFT',row,'TOPLEFT',iconSize+8,-4)
    row.name:SetPoint('TOPRIGHT',row,'TOPRIGHT',0,-4);row.name:SetWordWrap(false)
    row.from=text(row,9);row.from:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',iconSize+8,4)
    row.from:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',0,4);row.from:SetWordWrap(false)
   end
   local item,boss=match.item,match.boss.name
   row.name:SetText(item.name);row.name:SetTextColor(GetItemQualityColor(item.quality))
   row.from:SetText(boss);row.from:SetTextColor(.69,.72,.77)
   setSlot(row,item,boss,fromSearchInput)
  elseif row then hideSlot(row)end
 end
 for i=visible+1,#list.rows do hideSlot(list.rows[i])end
end
local function resultsPane(view)
 local list=CreateFrame('Frame',nil,view)
 list.rows={}
 list:EnableMouseWheel(true)
 local scroll=CreateFrame('Slider',nil,list)
 scroll:SetPoint('TOPRIGHT',list,'TOPRIGHT',0,-2)
 scroll:SetPoint('BOTTOMRIGHT',list,'BOTTOMRIGHT',0,3)
 scroll:SetWidth(13);scroll:SetOrientation('VERTICAL');scroll:SetValueStep(1)
 scroll:SetBackdrop(backdrop);scroll:SetBackdropColor(.08,.09,.11,.95)
 scroll:SetThumbTexture([[Interface\Buttons\UI-ScrollBar-Knob]])
 scroll:GetThumbTexture():SetSize(14,21)
 scroll:EnableMouseWheel(true)
 scroll:SetScript('OnValueChanged',function(_,value)
  if list.settingScroll then return end
  view.offset=math.floor(value+.5);paintResults(view)
 end)
 local function wheel(_,delta)scroll:SetValue(scroll:GetValue()-3*delta)end
 list:SetScript('OnMouseWheel',wheel);scroll:SetScript('OnMouseWheel',wheel)
 list.scroll,list.wheel=scroll,wheel
 return list
end
local function hideResults(view)
 if not view.results then return end
 view.results:Hide()
 for _,row in ipairs(view.results.rows)do hideSlot(row)end
end

local paint
-- Search draws the pack's item art immediately. Compare just the visible
-- results once typing pauses, including when the query was cleared.
local function finishSearch(view,elapsed)
 view.adviceDelay=view.adviceDelay-elapsed
 if view.adviceDelay>0 then return end
 view:SetScript('OnUpdate',nil)
 if view==panel and view.data then R.RefreshGearAdvice()end
end
local controlsHeight,detailsBelow
function R.SetQuestInsets(inset,listHeight,width,height,controls,below)
 if inset==questInset and listHeight==questHeight and width==detailWidth and height==detailHeight
    and controls==controlsHeight and below==detailsBelow then return end
 questInset,questHeight,detailWidth,detailHeight=inset,listHeight,width,height
 controlsHeight,detailsBelow=controls,below
 if R.IsOpen()then paint(panel)end
end
local function setBoss(view,index)
 if index<1 or index>#view.bosses or index==view.boss then return end
 view.boss,view.page=index,1
 paint(view)
end
local function setPage(view,delta)
 local page=math.max(1,math.min(view.pageCount,view.page+delta))
 if page~=view.page then view.page=page;paint(view)end
end
local function choice(title,value,selected,callback,level)
 local info=UIDropDownMenu_CreateInfo()
 info.text,info.arg1,info.checked=title,value,selected
 info.func=callback
 UIDropDownMenu_AddButton(info,level)
end
local function makePane(canvas)
 shade=CreateFrame('Frame',nil,canvas)
 shade:SetAllPoints(canvas);shade:EnableMouse(false)
 local dim=shade:CreateTexture(nil,'BACKGROUND');dim:SetAllPoints(shade);dim:SetTexture(white)
 dim:SetVertexColor(.055,.055,.055,.55)
 shade:Hide()
 local view=CreateFrame('Frame',nil,canvas)
 view:SetPoint('TOPRIGHT',canvas,'TOPRIGHT',-12,-41)
 view:SetFrameStrata('DIALOG')
 itemTip=CreateFrame('GameTooltip','StormUIDungeonLootTooltip',view,'GameTooltipTemplate')
 itemTip:SetFrameStrata('TOOLTIP');itemTip:SetClampedToScreen(true);itemTip:EnableMouse(false);itemTip:Hide()
 itemTip:HookScript('OnHide',stopTooltipWait)
 C.SetPanelAppearance(view,'window',.92)
 view:EnableMouse(true);view:EnableMouseWheel(true)
 view.slots,view.headings,view.query,view.offset={},{},'',0
 view.title=text(view,14);view.title:SetPoint('TOPLEFT',view,'TOPLEFT',13,-11)
 if view.title.SetWordWrap then view.title:SetWordWrap(false)end
 local close=CreateFrame('Button',nil,view,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',view,'TOPRIGHT',1,1);close:SetScript('OnClick',R.Close)
 view.previous=btn(view,'<',23,function()setBoss(view,view.boss-1)end)
 view.previous:SetPoint('TOPLEFT',view,'TOPLEFT',12,-35)
 view.next=btn(view,'>',23,function()setBoss(view,view.boss+1)end)
 view.next:SetPoint('LEFT',view.previous,'RIGHT',3,0)
 view.search=CreateFrame('EditBox','StormUIDungeonLootSearch',view,'InputBoxTemplate')
 view.search:SetPoint('TOPRIGHT',view,'TOPRIGHT',-14,-35)
 view.search:SetHeight(20);view.search:SetAutoFocus(false);view.search:SetMaxLetters(80)
 view.search:SetFontObject(GameFontHighlightSmall)
 E.UISearch.Attach(view.search,{native=true,placeholder='Search loot',onChange=function(value)
  value=value:lower()
  if not value:find('%w')then value=''end
  if value~=view.query then
   view.query,view.matches,view.offset=value,nil,0
   if view:IsVisible()and view.data then
    paint(view,true)
    local config=E.GearRack and E.GearRack.config
    if config and config.enabled and config.comparisonEnabled then
     view.adviceDelay=.12
     view:SetScript('OnUpdate',finishSearch)
    end
   end
  end
 end})
 view.bossChoice=CreateFrame('Frame','StormUIDungeonLootBossDropDown',view,'UIDropDownMenuTemplate')
 view.bossChoice:SetPoint('TOPLEFT',view,'TOPLEFT',2,-56)
 local function pickBoss(_,index)setBoss(view,index)end
 UIDropDownMenu_Initialize(view.bossChoice,function(_,level)
  level=level or 1
  local bosses=view.bosses or {}
  if level==1 and #bosses>20 then
   for first=1,#bosses,20 do
    local info=UIDropDownMenu_CreateInfo()
    info.text=('%d–%d'):format(first,math.min(#bosses,first+19))
    info.value,info.hasArrow,info.notCheckable=first,true,true
    UIDropDownMenu_AddButton(info,1)
   end
   return
  end
  local first=level==2 and tonumber(UIDROPDOWNMENU_MENU_VALUE)or 1
  for i=first,math.min(#bosses,first+19)do
   choice(bosses[i].name,i,i==view.boss,pickBoss,level)
  end
 end)
 view.modeChoice=CreateFrame('Frame','StormUIDungeonLootModeDropDown',view,'UIDropDownMenuTemplate')
 UIDropDownMenu_SetWidth(view.modeChoice,122)
 UIDropDownMenu_Initialize(view.modeChoice,function()
  for _,mode in ipairs(view.data and view.data.variants or {})do
   choice(modeText[mode],mode,view.mode==mode,function(_,value)
    if value~=view.mode then setVariant(view,value);paint(view)end
   end,1)
  end
 end)
 view.bossCount=text(view,10);view.bossCount:SetPoint('LEFT',view.next,'RIGHT',7,0)
 view.resultCount=text(view,10);view.resultCount:SetPoint('BOTTOMLEFT',view,'BOTTOMLEFT',13,10)
 view.pageText=text(view,10);view.pageText:SetPoint('BOTTOM',view,'BOTTOM',0,10)
 view.prevPage=btn(view,'<',23,function()setPage(view,-1)end)
 view.prevPage:SetPoint('BOTTOMLEFT',view,'BOTTOMLEFT',12,7)
 view.nextPage=btn(view,'>',23,function()setPage(view,1)end)
 view.nextPage:SetPoint('LEFT',view.prevPage,'RIGHT',3,0)
 view:SetScript('OnMouseWheel',function(_,delta)
  if view.query~=''then
   if view.results and view.results:IsShown()then view.results.wheel(view.results,delta)end
  else setPage(view,delta>0 and -1 or 1)end
 end)
 local function updateCached(slots,id)
  for _,slot in ipairs(slots)do
   if slot.item and (not id or slot.item.id==id)then
    cachedSlotTexture(slot)
   end
  end
 end
 view:SetScript('OnEvent',function(_,_,id,succeeded)
  if succeeded==false then return end
  id=tonumber(id)
  refreshItemTooltip(id)
  updateCached(view.slots,id)
  if view.results then updateCached(view.results.rows,id)end
 end)
 view:SetScript('OnHide',function()
  view:SetScript('OnUpdate',nil)
  shade:Hide()
  if view.watchItems then view:UnregisterEvent('GET_ITEM_INFO_RECEIVED');view.watchItems=nil end
  view.search:ClearFocus()
  for _,slot in ipairs(view.slots)do hideSlot(slot)end
  hideResults(view)
  view.matches,view.searchIndex,view.bossLayout=nil,nil,nil
  if CloseDropDownMenus and (UIDROPDOWNMENU_OPEN_MENU==view.bossChoice or UIDROPDOWNMENU_OPEN_MENU==view.modeChoice)then CloseDropDownMenus()end
 end)
 canvas:HookScript('OnSizeChanged',function()
  if view:IsShown()and view.context then paint(view)end
 end)
 view:Hide()
 C.RegisterEscapeWindow(view,R.Close)
 return view
end

paint=function(view,fromSearchInput)
 local canvas=view:GetParent()
 local canvasWidth,canvasHeight=canvas:GetWidth(),canvas:GetHeight()
 local inset,top=questInset,controlsHeight or 41
 local detailsInset=detailsBelow and math.max(inset,detailWidth+16)or inset+detailWidth
 local detailsBottom=detailHeight+(detailsBelow and questHeight+7 or 0)
 if canvasWidth-inset<185 then
  inset,top=12,math.max(top,41+math.max(questHeight,detailsBottom)+9)
 elseif detailWidth>0 then
  if canvasWidth-detailsInset>=185 then inset=detailsInset
  else top=math.max(top,41+detailsBottom+9)end
 end
 if canvasHeight-top<155 then R.Close();return end
 if view.top~=top then
  view.top=top;view:ClearAllPoints();view:SetPoint('TOPRIGHT',canvas,'TOPRIGHT',-12,-top)
 end
 local width=math.min(420,math.max(224,math.floor(canvasWidth*.57)))
 width=math.min(width,canvasWidth-12-inset)
 if width<164 then R.Close();return end
 local variantCount=#view.data.variants
 local showMode=variantCount>1 or variantCount==1 and view.mode~='N'
 local sideBySide=showMode and width>=338
 local heading=showMode and not sideBySide and 105 or 84
 local maxHeight=math.min(440,canvasHeight-top-13)
 if maxHeight<heading+(view.query~=''and resultHeight+23 or step+47)then R.Close();return end
 view:SetWidth(width)
 view.title:SetWidth(width-48)
 view.search:SetWidth(math.min(168,math.floor(width*.51)))
 UIDropDownMenu_SetWidth(view.bossChoice,width-(sideBySide and 211 or 53))
 UIDropDownMenu_SetText(view.modeChoice,modeText[view.mode]or '')
 if showMode then
  view.modeChoice:ClearAllPoints()
  view.modeChoice:SetPoint('TOPLEFT',view,'TOPLEFT',sideBySide and width-179 or 2,sideBySide and -56 or -79)
  view.modeChoice:Show()
 else view.modeChoice:Hide()end
 view.title:SetText(view.context.title)
 local boss=view.bosses[view.boss]
 view.bossCount:SetText(('%d / %d'):format(boss and view.boss or 0,#view.bosses))
 if width>=248 then view.bossCount:Show()else view.bossCount:Hide()end
 UIDropDownMenu_SetText(view.bossChoice,boss and boss.name or 'No loot listed')
 if view.boss>1 then view.previous:Enable()else view.previous:Disable()end
 if view.boss<#view.bosses then view.next:Enable()else view.next:Disable()end
 if view.query~=''then
  for _,slot in ipairs(view.slots)do hideSlot(slot)end
  for _,label in ipairs(view.headings)do label:Hide()end
  view.pageText:Hide();view.prevPage:Hide();view.nextPage:Hide()
  if not view.matches then view.matches=search(view)end
  if not view.results then view.results=resultsPane(view)end
  local list,found=view.results,#view.matches
  local visible=math.max(1,math.min(found,math.floor((maxHeight-heading-23)/resultHeight)))
  view:SetHeight(heading+visible*resultHeight+23)
  list:ClearAllPoints()
  list:SetPoint('TOPLEFT',view,'TOPLEFT',13,-heading)
  list:SetPoint('BOTTOMRIGHT',view,'BOTTOMRIGHT',-12,23)
  list.visible,list.maximum=visible,math.max(0,found-visible)
  list.settingScroll=true
  list.scroll:SetMinMaxValues(0,list.maximum)
  view.offset=math.min(view.offset,list.maximum)
  list.scroll:SetValue(view.offset)
  list.settingScroll=nil
  if list.maximum>0 then list.scroll:Show()else list.scroll:Hide()end
  view.resultCount:SetText(found==0 and 'No matching loot'or ('%d %s from all bosses'):format(found,found==1 and 'drop'or 'drops'))
  view.resultCount:Show();list:Show()
  paintResults(view,fromSearchInput)
  return
 end
 hideResults(view)
 view.resultCount:Hide()
 local cols=math.max(1,math.floor((width-24)/step))
 local items,pages=bossLayout(view,boss,cols,maxHeight-heading-27)
 view.pageCount=#pages;view.page=math.min(view.page,#pages)
 local layout=pages[view.page]
 local multi=#pages>1
 view:SetHeight(heading+layout.height+(multi and 27 or 12))
 if multi then
  view.pageText:SetText(('%d / %d'):format(view.page,#pages));view.pageText:Show()
  view.prevPage:Show();view.nextPage:Show()
  if view.page>1 then view.prevPage:Enable()else view.prevPage:Disable()end
  if view.page<#pages then view.nextPage:Enable()else view.nextPage:Disable()end
 else view.pageText:Hide();view.prevPage:Hide();view.nextPage:Hide()end
 local labelCount,itemCount=0,0
 for _,row in ipairs(layout.rows)do
  local y=-heading-row.y
  if row.category then
   labelCount=labelCount+1
   local label=view.headings[labelCount]
   if not label then label=text(view,11);view.headings[labelCount]=label end
   label:SetPoint('TOPLEFT',view,'TOPLEFT',13,y)
   label:SetText(labels[row.category]);label:SetTextColor(.94,.79,.47);label:Show()
  else
   for i=row.first,row.last do
    itemCount=itemCount+1
    local slot=view.slots[itemCount]
    if not slot then slot=itemSlot(view);view.slots[itemCount]=slot end
    slot:SetPoint('TOPLEFT',view,'TOPLEFT',13+(i-row.first)*step,y)
    setSlot(slot,items[i],nil,fromSearchInput)
   end
  end
 end
 for i=itemCount+1,#view.slots do
  hideSlot(view.slots[i])
 end
 for i=labelCount+1,#view.headings do view.headings[i]:Hide()end
end

function R.IsOpen()return panel and panel:IsVisible()end
function R.RefreshGearAdvice()
 if not R.IsOpen()then return end
 local function refresh(slots)
  for _,slot in ipairs(slots)do
   if slot.item and slot:IsVisible()then cachedSlotTexture(slot)end
  end
 end
 refresh(panel.slots)
 if panel.results then refresh(panel.results.rows)end
end
function R.Close()
 if panel then panel:Hide();panel.data,panel.context,panel.bosses=nil,nil,nil end
end
function R.Open(canvas,context,data)
 if panel and panel:GetParent()~=canvas then R.Close();panel=nil end
 if not panel then panel=makePane(canvas)end
 panel.search:SetText('')
 panel.context,panel.data,panel.bosses=context,decode(data),nil
 setVariant(panel,availableMode(panel.data,context))
 shade:SetFrameLevel(canvas:GetFrameLevel()+1)
 panel:SetFrameLevel(canvas:GetFrameLevel()+12)
 shade:Show();panel:Show()
 -- Older 3.3.5 clients may only populate cached item details on the next hover.
 panel.watchItems=pcall(panel.RegisterEvent,panel,'GET_ITEM_INFO_RECEIVED')
 paint(panel)
end
function R.Update(context)
 if not R.IsOpen()or not panel.data then return end
 local floorChanged=context.floor~=panel.context.floor
 local changedMode=context.difficulty~=panel.context.difficulty or context.players~=panel.context.players
 panel.context=context
 if floorChanged then panel.bosses=nil end
 if floorChanged or changedMode then
  setVariant(panel,changedMode and availableMode(panel.data,context)or panel.mode)
  paint(panel)
 end
end
end

