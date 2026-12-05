-- Native crafting and trainer search, plus a read-only recipe catalogue.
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
local ROW=18

local function enabled(state)
 return E.ModuleEnabled('interface')and E.Settings('interface')[state.setting]~=false
end
local function catalogueEnabled()
 return E.ModuleEnabled('interface')and E.Settings('interface').professionRecipes~=false
end

local function skillKey(name)
 if not name then return end
 for key,spell in pairs(keys)do if GetSpellInfo(spell)==name then return key end end
end

local function data()
 if E.ProfessionRecipes then return E.ProfessionRecipes end
 local reason
 if LoadAddOn then local _,failure=LoadAddOn('StormUIProfessionData');reason=failure end
 return E.ProfessionRecipes,reason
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

local function newSearch(frame,onQuery)
 local U=E.ResourceConfigUI
 local box=U and U.EditBox(frame,113,18)or CreateFrame('EditBox',nil,frame,'InputBoxTemplate')
 box:SetSize(113,18);box:SetAutoFocus(false);box:SetMaxLetters(100)
 box:SetFontObject(GameFontHighlightSmall);box:SetTextInsets(6,18,0,0);box:SetJustifyV('MIDDLE')
 local placeholder=box:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
 placeholder:SetPoint('LEFT',6,0);placeholder:SetText(SEARCH or'Search')
 local close=CreateFrame('Button',nil,box,'UIPanelCloseButton')
 close:SetSize(17,17);close:SetPoint('RIGHT',-1,0);close:Hide()
 local function clear()box:SetText('');box:ClearFocus()end
 close:SetScript('OnClick',clear);box:SetScript('OnEscapePressed',clear)
 box:SetScript('OnEnterPressed',function(self)self:ClearFocus()end)
 box:SetScript('OnTextChanged',function(self)
  local value=self:GetText():lower():match('^%s*(.-)%s*$')
  if value~=''then close:Show();placeholder:Hide()else close:Hide();placeholder:Show()end
  onQuery(value)
 end)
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

local function makeList(parent)
 local list=CreateFrame('Frame',nil,parent)
 list:EnableMouse(true);list:EnableMouseWheel(true);list.rows={};list.entries={};list.offset=0
 local background=list:CreateTexture(nil,'BACKGROUND')
 background:SetAllPoints(list);background:SetTexture(.047,.039,.029,1)
 local empty=list:CreateFontString(nil,'OVERLAY','GameFontDisableSmall')
 empty:SetPoint('TOPLEFT',6,-8);empty:SetPoint('TOPRIGHT',-6,-8)
 empty:SetJustifyH('CENTER');empty:SetText('No matches')
 local scroll=CreateFrame('Slider',nil,list)
 scroll:SetPoint('TOPRIGHT',-3,-17);scroll:SetPoint('BOTTOMRIGHT',-3,17);scroll:SetWidth(16)
 scroll:SetOrientation('VERTICAL');scroll:SetValueStep(1);scroll:EnableMouse(true);scroll:EnableMouseWheel(true)
 scroll:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
 scroll:SetBackdropColor(.09,.08,.06,1)
 scroll:SetThumbTexture([[Interface\Buttons\UI-ScrollBar-Knob]])
 local thumb=scroll:GetThumbTexture()
 thumb:SetSize(16,21)
 local function arrow(direction,edge,offset,step)
  local b=CreateFrame('Button',nil,list);b:SetSize(16,16)
  b:SetPoint(edge,list,edge,-3,offset)
  local path=[[Interface\Buttons\UI-ScrollBar-Scroll]]..direction..'Button-'
  b:SetNormalTexture(path..'Up');b:SetPushedTexture(path..'Down')
  b:SetDisabledTexture(path..'Disabled')
  b:SetScript('OnClick',function()scroll:SetValue(scroll:GetValue()+step)end)
  return b
 end
 local up=arrow('Up','TOPRIGHT',-1,-1)
 local down=arrow('Down','BOTTOMRIGHT',1,1)
 local maximum=0
 function list:Render()
  local visible=math.max(1,math.floor((self:GetHeight()-3)/ROW))
  for i=1,visible do
   local row=self.rows[i]
   if not row then
    row=CreateFrame('Button',nil,self);self.rows[i]=row
    row:SetHeight(ROW);row:SetPoint('TOPLEFT',5,-(i-1)*ROW-2);row:SetPoint('TOPRIGHT',-23,-(i-1)*ROW-2)
    row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]],'ADD')
    row.left=row:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall')
    row.left:SetPoint('LEFT',4,0);row.left:SetJustifyH('LEFT');row.left:SetWordWrap(false)
    row.right=row:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall')
    row.right:SetPoint('RIGHT',-3,0);row.right:SetJustifyH('RIGHT')
    row.left:SetPoint('RIGHT',row.right,'LEFT',-6,0)
    row:SetScript('OnClick',function(button)if button.entry and button.entry.click then button.entry.click(button.entry)end end)
    row:SetScript('OnEnter',function(button)if button.entry and button.entry.tip then button.entry.tip(button,button.entry)end end)
    row:SetScript('OnLeave',clearTip)
   end
   local entry=self.entries[self.offset+i]
   local changed=row.entry~=entry
   row.entry=entry
   if entry then
    row.left:SetText(entry.label);row.right:SetText(entry.detail or'')
    row.left:SetTextColor(unpack(entry.color));row:Show()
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

local function updateSearch(state)
 if state.busy or not state.box or state.query==''or not enabled(state)or not _G[state.frame]:IsShown()then return end
 local list=state.list;local entries,header={},''
 local craft=state==configs.craft
 for index=1,_G[state.count]()do
  local name,sub,third=_G[state.info](index)
  local kind=craft and sub or third
  if kind=='header'then header=name or''
  elseif name then
   local rank=not craft and GetTrainerServiceSkillReq and tonumber((select(2,GetTrainerServiceSkillReq(index))))
   local subtitle=craft and ''or sub or''
   if queryMatches(state.query,name,header,subtitle,tostring(rank or''))then
    local r,g,b
    local color=craft and TradeSkillTypeColor and TradeSkillTypeColor[kind]
    if color then r,g,b=color.r,color.g,color.b end
    entries[#entries+1]={label=name,detail=rank and rank>0 and tostring(rank)or subtitle,
     color=r and {r,g,b}or trainerColors[kind]or ordinary,index=index,
     click=function(entry)_G[state.select](entry.index)end}
   end
  end
 end
 list:Show();list:Refresh(entries)
end

local function trainerInfo(index)
 local name,sub,kind=GetTrainerServiceInfo(index)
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

local function setQuery(state,value)
 if state.busy or state.query==value then return end
 state.busy=true
 local name,rank,id=selection(state)
 local prior=state.query;state.query=value
 if value~=''and prior==''then
  state.restore=openHeaders(state)
 elseif value==''then
  closeHeaders(state,state.restore);state.restore=nil
  state.list:Hide()
  _G[state.update]()
 end
 if prior==''or value==''then restoreSelection(state,name,rank,id)end
 if state==configs.trainer and prior==''then markTrainerRows()end
 state.list:ResetScroll();state.busy=false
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
local function recipeTip(button,entry)
 local row=entry.recipe
 hoveredRecipe=button
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 GameTooltip:ClearLines()
 local waiting
 if row[4]>0 then
  local _,link=GetItemInfo(row[4])
  waiting=not link
  GameTooltip:SetHyperlink(link or ('item:%d:0:0:0:0:0:0:0'):format(row[4]))
 else GameTooltip:SetSpellByID(row[1])end
 if not GameTooltip:NumLines() or GameTooltip:NumLines()==0 then GameTooltip:AddLine(entry.label,1,.82,.35)end
 GameTooltip:AddLine(' ')
 local skill=GetSpellInfo(keys[row[2]])or 'Profession'
 local required=entry.min>0 and ('Requires %s (%d)'):format(skill,entry.min)or ('Required %s skill unknown'):format(skill)
 GameTooltip:AddLine(required,1,1,1)
 GameTooltip:AddLine(acquire(row),1,.82,.35,true)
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
    list[#list+1]={label=label,detail=minimum>0 and tostring(minimum)or'—',min=minimum,
     color=minimum>0 and minimum<=(rank or 0) and canLearn or locked,recipe=row,tip=recipeTip}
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
  frame:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],
   edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],edgeSize=20,insets={left=4,right=4,top=4,bottom=4}})
  frame:SetBackdropColor(.045,.033,.025,1)
  local backing=frame:CreateTexture(nil,'BACKGROUND',nil,-8)
  backing:SetPoint('TOPLEFT',5,-5);backing:SetPoint('BOTTOMRIGHT',-5,5)
  backing:SetTexture(.045,.033,.025,1)
  local title=frame:CreateFontString(nil,'OVERLAY','GameFontNormal')
  title:SetPoint('TOPLEFT',14,-14);title:SetText('Unlearned recipes')
  local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-3,-3)
  close:SetScript('OnClick',function()frame:Hide()end)
  frame.search=newSearch(frame,function(value)frame.query=value;frame.list:ResetScroll();recipeList(state)end)
  frame.search:SetPoint('TOPLEFT',14,-36);frame.search:SetWidth(185)
  local skill=frame:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  skill:SetPoint('TOPRIGHT',-25,-40);skill:SetText('Skill')
  frame.list=makeList(frame);frame.list:SetSize(279,357);frame.list:SetPoint('TOPLEFT',12,-62);frame.list:Show()
 end
 local frame=state.pane
 if frame:IsShown()and frame.open then frame:Hide();frame.open=nil
 else frame.open=true;frame.learned=nil;frame:Show();recipeList(state)end
end

local detailsMaxHeight=214
local detailsPadding=9
local productScanner
local function estimate(link,yield,reagents,readMaterial,recipe)
 local market=E.AuctionHouse
 local price=market and market.ProfessionPriceProvider and market.ProfessionPriceProvider()
 if not (price and link and yield and yield>0 and reagents>0)then return end
 local name=GetItemInfo(link)
 local sale=name and price(name)
 if type(sale)~='number'or sale<=0 then return end
 local cost=0
 for i=1,reagents do
  local reagent,quantity=readMaterial(recipe,i)
  local unit=reagent and price(reagent)
  if type(unit)~='number'or unit<=0 or not quantity or quantity<=0 then return end
  cost=cost+unit*quantity
 end
 return math.floor(cost+.5),math.floor(sale*yield-cost+.5)
end
local function trainerMaterial(recipe,index)
 return GetItemInfo(recipe[8+index*2]),recipe[9+index*2]
end
local function craftMaterial(recipe,index)
 local name,_,quantity=GetTradeSkillReagentInfo(recipe,index)
 return name,quantity
end
local function coins(copper)
 if copper==0 then return '0c'end
 return GetCoinTextureString and GetCoinTextureString(copper,10)or tostring(copper)..'c'
end
local function drawEstimate(frame,y,width,cost,profit)
 local row=frame.marketEstimate
 if not cost then if row then row:Hide()end;return 0 end
 if not row then
  row=frame:CreateFontString(nil,'ARTWORK','GameFontHighlightSmall');frame.marketEstimate=row
  row:SetJustifyH('LEFT');row:SetWordWrap(false)
 end
 row:ClearAllPoints();row:SetPoint('TOPLEFT',frame,'TOPLEFT',detailsPadding,-y);row:SetWidth(width)
 local sign=profit<0 and '-' or profit>0 and '+' or ''
 local color=profit<0 and '|cffff7777'or profit>0 and '|cff73d886'or '|cffffffff'
 row:SetText('Make '..coins(cost)..'    Est. profit '..color..sign..coins(math.abs(profit))..'|r')
 row:Show()
 return 16
end
local function productTip(self)
 if not self.link then return end
 GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
 GameTooltip:SetHyperlink(self.link);GameTooltip:Show()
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
 local width=frame:GetWidth()
 if frame.link==link and frame.statWidth==width and frame.maxLines==maxLines then frame:Show();return frame.textHeight end
 if not productScanner then productScanner=CreateFrame('GameTooltip','StormUIProfessionProductScanner',UIParent,'GameTooltipTemplate')end
 productScanner:SetOwner(UIParent,'ANCHOR_NONE');productScanner:ClearLines();productScanner:SetHyperlink(link)
 local lines=math.min(maxLines or 40,productScanner:NumLines())
 local height=0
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
  row:ClearAllPoints();row:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-height)
  row:SetText(extra and text..'    '..extra or text)
  if left then row:SetTextColor(left:GetTextColor())end
  row:Show()
  height=height+math.max(12,not maxLines and row.GetStringHeight and math.ceil(row:GetStringHeight())+1 or 0)
 end
 productScanner:Hide()
 for i=lines+1,#frame.stats do frame.stats[i]:Hide()end
 if height==0 then frame.link=nil;frame:Hide();return 0 end
 local refresh=frame.link and frame.link~=link and GameTooltip.GetOwner and GameTooltip:GetOwner()==frame
 frame.link,frame.statWidth,frame.maxLines,frame.textHeight=link,width,maxLines,height
 frame:SetHeight(height);frame:Show()
 if refresh then GameTooltip:Hide();productTip(frame)end
 return height
end
local function craftStyle(frame)
 frame:SetBackdrop({bgFile=[[Interface\Tooltips\UI-Tooltip-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
  edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 frame:SetBackdropColor(.09,.065,.04,.72)
end
local function newDetails()
 local frame=CreateFrame('Frame',nil,ClassTrainerFrame)
 local label=frame:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 frame:SetWidth(284);frame:SetPoint('TOPLEFT',ClassTrainerDetailScrollFrame,'TOPLEFT',6,-104)
 craftStyle(frame)
 label:SetPoint('TOPLEFT',detailsPadding,-detailsPadding);label:SetText(REAGENTS or'Reagents')
 frame.reagents={};frame.product=newProduct(frame)
 return frame
end

local function displayDetails()
 local state=configs.trainer
 local frame=state.details
 if not P.states.trainers.owned or not ClassTrainerFrame:IsShown()or not IsTradeskillTrainer()then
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
    GameTooltip:SetOwner(button,'ANCHOR_RIGHT');GameTooltip:SetHyperlink('item:'..button.item);GameTooltip:Show()
   end)
   row:SetScript('OnLeave',function()GameTooltip:Hide()end)
  end
  local item,needed=recipe[8+i*2],recipe[9+i*2]
  row.item=item
  local name=GetItemInfo(item)
  row.icon:SetTexture(GetItemIcon(item)or [[Interface\Icons\INV_Misc_QuestionMark]])
  local have=GetItemCount(item)or 0
  row.label:SetText(('%d/%d  %s'):format(have,needed,name or ('Item '..item)))
  row.label:SetTextColor(unpack(have>=needed and ordinary or locked));row:Show()
 end
 for i=count+1,#frame.reagents do frame.reagents[i]:Hide()end
 local offset=detailsPadding+22+math.ceil(count/2)*31
 local link=recipe[4]>0 and select(2,GetItemInfo(recipe[4]))
 local output=E.ProfessionMinimumCraftYield and E.ProfessionMinimumCraftYield[recipe[1]]
 local cost,profit=estimate(link,output,count,trainerMaterial,recipe)
 offset=offset+drawEstimate(frame,offset,284-2*detailsPadding,cost,profit)
 local product=frame.product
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
 if frame and frame.product.link and TradeSkillFrame:IsVisible()then
  local count=GetTradeSkillNumReagents and GetTradeSkillNumReagents(TradeSkillFrame.selectedSkill)or 0
  positionCraftProduct(frame,TradeSkillDetailScrollChildFrame,count)
 end
end
local function displayCraftProduct()
 local child=TradeSkillDetailScrollChildFrame
 if not child then return end
 local link=E.ModuleEnabled('interface') and TradeSkillFrame:IsShown() and craftingLink()
 local id=link and tonumber(link:match('item:(%d+)'))
 local waiting=id and not GetItemInfo(id)
 craft.pendingProduct=waiting and id or nil
 if not link or waiting then
  if craft.productPanel then craft.productPanel:Hide();craftHeight()end
  return
 end
 local index=TradeSkillFrame.selectedSkill
 local count=GetTradeSkillNumReagents and GetTradeSkillNumReagents(index)or 0
 local frame=craft.productPanel
 if not frame then
  frame=CreateFrame('Frame',nil,child);craftStyle(frame)
  frame.product=newProduct(frame)
  craft.productPanel=frame
 end
 local width=math.max(80,child:GetWidth()-12)
 if frame:GetWidth()~=width then frame:SetWidth(width);frame.product:SetWidth(width-2*detailsPadding)end
 local output=GetTradeSkillNumMade and GetTradeSkillNumMade(index)
 local cost,profit=estimate(link,output,count,craftMaterial,index)
 local marketHeight=drawEstimate(frame,detailsPadding,width-2*detailsPadding,cost,profit)
 if frame.marketHeight~=marketHeight then
  frame.product:ClearAllPoints();frame.product:SetPoint('TOPLEFT',frame,'TOPLEFT',detailsPadding,-detailsPadding-marketHeight)
  frame.marketHeight=marketHeight
 end
 local height=drawProduct(frame.product,link)
 if height==0 then frame:Hide();craftHeight();return end
 frame:SetHeight(height+marketHeight+2*detailsPadding)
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
 local waiting=visible and craft.pendingProduct~=nil
 if waiting~=craft.waiting then
  craft.waiting=waiting
  if waiting then events:RegisterEvent('GET_ITEM_INFO_RECEIVED')else events:UnregisterEvent('GET_ITEM_INFO_RECEIVED')end
 end
end

local function layout(state)
 if not state.box then return end
 local root=_G[state.frame];local list=_G[state.scroll];local craft=state==configs.craft
 local wide=P.states[craft and'professions'or'trainers'].owned
 state.box:ClearAllPoints()
 if craft then
  state.box:SetPoint('TOPRIGHT',TradeSkillFrameEditBox,'TOPRIGHT',0,1)
 elseif wide then state.box:SetPoint('RIGHT',ClassTrainerFrameFilterDropDown,'LEFT',-41,-2)
 else state.box:SetPoint('TOPRIGHT',root,'TOPRIGHT',-127,-54)end
 state.list:ClearAllPoints();state.list:SetPoint('TOPLEFT',list,'TOPLEFT',1,-1)
 state.list:SetSize(list:GetWidth(),math.max(1,list:GetHeight()-2))
 state.list:SetFrameLevel(root:GetFrameLevel()+7)
 if craft then
  state.open:ClearAllPoints()
  if wide then state.open:SetPoint('RIGHT',TradeSkillFrameCloseButton,'LEFT',-7,0)
  else state.open:SetPoint('TOPLEFT',root,'TOPRIGHT',-34,-27)end
 end
end

local watcher=CreateFrame('Frame')
local function watchTrainer()
 for _,event in ipairs({'BAG_UPDATE','TRAINER_UPDATE','GET_ITEM_INFO_RECEIVED'})do
  if configs.trainer.details and configs.trainer.details:IsShown()and ClassTrainerFrame:IsShown()and P.states.trainers.owned then watcher:RegisterEvent(event)
  else watcher:UnregisterEvent(event)end
 end
end
watcher:SetScript('OnEvent',function()displayDetails();watchTrainer()end)

local function prepare(state)
 local root=_G[state.frame]
 if not root or not _G[state.scroll]or not _G[state.info]or not _G[state.update]then return end
 local craft=state==configs.craft
 if not state.box then
  state.query='';state.list=makeList(root);state.box=newSearch(root,function(value)setQuery(state,value)end)
  if craft then
   local open=CreateFrame('Button',nil,root,'UIPanelButtonTemplate')
   state.open=open;open:SetSize(144,20);open:SetText('Unlearned recipes')
   open:SetScript('OnClick',function()openCatalogue(state)end)
  end
  hooksecurefunc(state.update,function()
   if state.busy or not enabled(state)or not root:IsShown()then return end
   if craft and TradeSkillFrameEditBox then TradeSkillFrameEditBox:Hide()end
   updateSearch(state)
  end)
  if not craft then hooksecurefunc(state.select,function()
   if not state.busy then displayDetails();watchTrainer()end
  end)end
  if craft then
   hooksecurefunc(state.select,function()if not state.busy then updateCraftProduct()end end)
   if TradeSkillSkillIcon and TradeSkillItem_OnEnter then TradeSkillSkillIcon:HookScript('OnEnter',watchCraftIcon)end
  end
  root:HookScript('OnShow',function()B.Apply();if not craft then markTrainerRows();displayDetails();watchTrainer()end end)
  root:HookScript('OnHide',function()
   state.box:SetText('');state.box:ClearFocus()
   if state.pane then state.pane:Hide();state.pane.open=nil end
   if state.details then state.details:Hide();watchTrainer()end
   if craft then updateCraftProduct()end
  end)
  if craft then
   local events=CreateFrame('Frame',nil,root);state.events=events
   events:SetScript('OnEvent',function(_,event,item,cached)
    if event=='GET_ITEM_INFO_RECEIVED'then
     if item==state.pendingProduct and cached~=false then updateCraftProduct()end
     return
    end
    if root:IsShown() and not state.busy then updateCraftProduct()end
    if state.pane and state.pane:IsVisible()and not(state.busy or state.pane.building)then
     if state.pane.learned then scanLearned(state.pane.learned)end
     recipeList(state)
    end
   end)
  end
 end
end

function B.Apply()
 for _,state in pairs(configs)do
  local catalogue=state==configs.craft and catalogueEnabled()
  if enabled(state)or catalogue or state==configs.craft and E.ModuleEnabled('interface')
   or state==configs.trainer and P.states.trainers.owned then prepare(state)end
  if state.box then
   local active=enabled(state)
   if active or catalogue then layout(state)end
   if active then state.box:Show()
   else state.box:SetText('');state.box:Hide();state.list:Hide()end
   if state==configs.craft then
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

local prior=P.ApplySettings
P.ApplySettings=function(...)
 prior(...)
 if not InCombatLockdown()then B.Apply()end
end
local driver=CreateFrame('Frame')
driver:RegisterEvent('ADDON_LOADED')
driver:SetScript('OnEvent',function(_,_,name)
 if name=='Blizzard_TradeSkillUI'or name=='Blizzard_TrainerUI'then B.Apply()end
end)
end
