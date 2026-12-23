-- Run from src with run-lua51.py.
local frames,Frame={},{}
Frame.__index=Frame
function Frame:SetSize(w,h)self.width,self.height=w,h end
function Frame:SetWidth(w)self.width=w end
function Frame:SetHeight(h)self.height=h end
function Frame:GetWidth()return self.width end
function Frame:GetHeight()return self.height end
function Frame:GetTop()return 0 end
function Frame:GetLeft()return 0 end
function Frame:GetBottom()return -72 end
function Frame:GetFrameLevel()return 1 end
function Frame:GetParent()return self.parent end
function Frame:GetStringHeight()return 12 end
function Frame:GetStringWidth()return #(self.text or '')*6 end
function Frame:SetAlpha(value)self.alpha=value end
function Frame:GetAlpha()return self.alpha or 1 end
function Frame:EnableMouse(value)self.mouse=value end
function Frame:IsMouseEnabled()return self.mouse~=false end
function Frame:SetTextColor(...)self.color={...}end
function Frame:GetTextColor()return 1,1,1 end
function Frame:GetNumber()return self.number or 1 end
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:Show()
 local changed=not self.shown;self.shown=true
 if changed and self.scripts.OnShow then self.scripts.OnShow(self)end
end
function Frame:Hide()
 local changed=self.shown;self.shown=false
 if changed and self.scripts.OnHide then self.scripts.OnHide(self)end
end
function Frame:SetScript(event,callback)self.scripts[event]=callback end
function Frame:HookScript(event,callback)
 local before=self.scripts[event]
 self:SetScript(event,function(...)
  if before then before(...)end
  callback(...)
 end)
end
function Frame:RegisterEvent(event)self.events[event]=true end
function Frame:UnregisterEvent(event)self.events[event]=nil end
function Frame:SetText(value)
 if value==self.text then return end
 self.text=value
 if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self)end
end
function Frame:GetText()return self.text end
function Frame:SetMinMaxValues(lo,hi)
 self.lo,self.hi=lo,hi
 self:SetValue(self:GetValue())
end
function Frame:GetValue()return self.value or 0 end
function Frame:SetValue(value)
 value=math.max(self.lo or 0,math.min(self.hi or 0,value))
 if value==self.value then return end
 self.value=value
 if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value)end
end
function Frame:Enable()self.disabled=false end
function Frame:Disable()self.disabled=true end
function Frame:GetThumbTexture()return self.thumb end
function Frame:SetThumbTexture()self.thumb=CreateFrame('Texture',nil,self)end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:SetOwner(owner)self.owner=owner end
function Frame:GetOwner()return self.owner end
function Frame:ClearLines()self.lines={}end
function Frame:NumLines()return #self.lines end
function Frame:AddLine(label)self.lines[#self.lines+1]=label end
function Frame:AddDoubleLine(left,right)self:AddLine(left..' = '..right)end
function Frame:SetTexture(texture)self.texture=texture end
local noop=function()end
Frame.SetVertexColor=noop
Frame.SetGradientAlpha=noop
for _,method in ipairs({
 'SetPoint','ClearAllPoints','SetAllPoints','SetBackdrop','SetBackdropColor','SetTexCoord',
 'SetWordWrap','SetJustifyH','SetJustifyV','SetOrientation','SetValueStep','EnableMouseWheel',
 'SetHighlightTexture','SetNormalTexture','SetPushedTexture','SetDisabledTexture','SetFrameLevel',
 'SetAutoFocus','SetMaxLetters','SetFontObject','SetNormalFontObject','SetTextInsets','ClearFocus','LockHighlight','UnlockHighlight',
 'UpdateScrollChildRect','SetClampedToScreen',
})do Frame[method]=noop end
function CreateFrame(kind,name,parent,template)
 local frame=setmetatable({kind=kind,name=name,parent=parent,template=template,shown=true,width=296,height=240,
  scripts={},events={},lines={}},Frame)
 frames[#frames+1]=frame
 if name then _G[name]=frame end
 return frame
end
function hooksecurefunc(owner,name,callback)
 if not callback then owner,name,callback=_G,owner,name end
 local original=assert(owner[name],name)
 owner[name]=function(...)original(...);callback(...)end
end
local function tick()
 for _=1,3 do
  for _,frame in ipairs(frames)do
   if frame:IsVisible()and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,.02)end
  end
 end
end
local function fire(event,...)
 for _,frame in ipairs(frames)do
  if frame.events[event]then frame.scripts.OnEvent(frame,event,...)end
 end
 tick()
end
local function button(parent,label)
 for _,frame in ipairs(frames)do
  if frame.kind=='Button'and frame:IsVisible()and (frame.text==label or frame.sortHelp==label) then
   local ancestor=frame.parent
   while ancestor and ancestor~=parent do ancestor=ancestor.parent end
   if ancestor then return frame end
  end
 end
 error('Button missing: '..label)
end
local function click(frame)
 assert(frame:IsVisible()and not frame.disabled,'Action is disabled or hidden')
 frame.scripts.OnClick(frame,'LeftButton')
 tick()
end
local function visibleText(parent,fragment)
 for _,frame in ipairs(frames)do
  if frame.kind=='FontString'and frame:IsVisible()and frame.text and frame.text:find(fragment,1,true)then
   local ancestor=frame.parent
   while ancestor and ancestor~=parent do ancestor=ancestor.parent end
   if ancestor then return frame.text end
  end
 end
 error('Text missing: '..fragment)
end
local function entries()
 local rows={}
 for _,frame in ipairs(frames)do
  if frame.entry and frame:IsVisible()and frame.parent.priceColumns then rows[#rows+1]=frame.entry end
 end
 return rows
end
local function recipeButton(name)
 for _,frame in ipairs(frames)do
  if frame.entry and frame.entry.recipe and frame:IsVisible()and frame.entry.recipe.name==name then return frame end
 end
 error('Recipe row missing: '..name)
end

UIParent=CreateFrame('Frame')
GameTooltip=CreateFrame('GameTooltip')
ITEM_BIND_ON_PICKUP='Binds when picked up'
ITEM_BIND_ON_EQUIP='Binds when equipped'
local function link(id)return '|cffffffff|Hitem:'..id..':0:0:0:0:0:0:0|h[Item '..id..']|h|r'end
local function itemID(value)return type(value)=='number'and value or tonumber(value:match('item:(%d+)'))end
local uncached={}
local itemClasses,itemBindings,bindingScans={},{},{}
function GetItemInfo(value)
 local id=itemID(value)
 if id and not uncached[id]then return 'Item '..id,link(id),nil,nil,nil,itemClasses[id]end
end
function Frame:SetHyperlink(hyperlink)
 self:ClearLines()
 local id=itemID(hyperlink)
 if not id or uncached[id]then return end
 if self.name=='StormUIProfessionBindingScanner'then bindingScans[id]=(bindingScans[id]or 0)+1 end
 self:AddLine('Item '..id)
 self:AddLine(itemBindings[id]or id==24 and ITEM_BIND_ON_PICKUP or 'Item stats')
 if self.name then
  for i,line in ipairs(self.lines)do
   local regionName=self.name..'TextLeft'..i
   local region=_G[regionName]or CreateFrame('FontString',regionName,self)
   region:SetText(line)
  end
 end
end
function GetItemIcon()return 'icon'end
local bags={[10]=1,[11]=0,[12]=0}
function GetItemCount(item,includeBank)
 assert(not includeBank)
 return bags[itemID(item)]or 0
end
function GetCoinTextureString(value)return value..'c'end
local now=1000
function time()return now end
function InCombatLockdown()return false end
function GetRealmName()return 'Epoch' end
function UnitName()return 'Crafter' end
local bankOpen,bankStock,bankLocked=false,0,false
local containers={
 GetContainerNumSlots=function(bag)return (bag==0 or bag==-1 and bankOpen)and 1 or 0 end,
 GetContainerItem=function(bag,slot)
  if bag==0 and slot==1 and bags[10] and bags[10]>0 then return 10,link(10),bags[10],false,true end
  if bag==-1 and slot==1 and bankOpen and bankStock>0 then return 10,link(10),bankStock,bankLocked,true end
 end,
}
local shift=false
function IsShiftKeyDown()return shift end

local variable={name='Variable',spell=3931,product=20,first=1,last=3,mats={{10,2},{11,3},{10,1}}}
local service={name='Service',spell=4000,first=1,last=1,mats={{11,1}}}
local cheap={name='Cheap',spell=4001,product=21,first=1,last=1,mats={{11,1}}}
local unknown={name='Unknown',spell=4002,product=22,first=1,last=1,mats={{12,1},{11,1}}}
local absent={name='Absent',spell=4003,product=23,first=1,last=1,mats={{11,1}}}
local bound={name='Bound',spell=4004,product=24,first=1,last=1,mats={{11,1}}}
local stale={name='Stale',spell=4005,product=25,first=1,last=1,mats={{11,1}}}
local recipes={{name='First',open=true,variable,service,cheap},{name='Second',open=false,unknown,absent,bound,stale}}
local function rows()
 local result={}
 for _,group in ipairs(recipes)do
  result[#result+1]=group
  if group.open then for _,recipe in ipairs(group)do result[#result+1]=recipe end end
 end
 return result
end
function GetNumTradeSkills()return #rows()end
local craftable=0
TradeSkillTypeColor={optimal={r=1,g=.5,b=.125}}
function GetTradeSkillInfo(index)
 local row=rows()[index]
 if row then return row.name,row.spell and 'optimal'or 'header',row==variable and craftable or 0,row.open end
end
function GetTradeSkillLine()return 'Engineering',300 end
function GetTradeSkillRecipeLink(index)
 local spell=rows()[index].spell
 return spell and 'enchant:'..spell
end
function GetTradeSkillItemLink(index)
 local row=rows()[index]
 if row.spell then return row.product and link(row.product)or 'enchant:'..row.spell end
end
function GetTradeSkillNumMade(index)local row=rows()[index];return row.first,row.last end
function GetTradeSkillNumReagents(index)return #rows()[index].mats end
function GetTradeSkillReagentInfo(index,reagent)
 local item=rows()[index].mats[reagent]
 return 'Item '..item[1],nil,item[2],bags[item[1]]
end
function GetTradeSkillReagentItemLink(index,reagent)return link(rows()[index].mats[reagent][1])end
function ExpandTradeSkillSubClass(index)rows()[index].open=true end
function CollapseTradeSkillSubClass(index)rows()[index].open=false end
function TradeSkillFrame_SetSelection(index)TradeSkillFrame.selectedSkill=index end
function TradeSkillFrame_Update()end
function ClassTrainerFrame_Update()end
function ClassTrainer_SetSelection(index)ClassTrainerFrame.selectedService=index end
function GetNumTrainerServices()return 1 end
function GetTrainerServiceInfo()return variable.name,nil,'available'end
function GetTrainerServiceSkillReq()return 'Engineering',20 end
function IsTradeskillTrainer()return true end
function GetSpellInfo(id)
 return id==9999 and 'Unlearned gloves'or id==4036 and 'Engineering'or id==variable.spell and variable.name
end
local craft=CreateFrame('Frame','TradeSkillFrame',UIParent);craft:Hide()
local trainer=CreateFrame('Frame','ClassTrainerFrame',UIParent);trainer:Hide()
CreateFrame('Frame','AuctionFrame',UIParent):Show()
for _,name in ipairs({'TradeSkillListScrollFrame','TradeSkillDetailScrollFrame','TradeSkillDetailScrollChildFrame',
 'TradeSkillFrameEditBox','TradeSkillFrameCloseButton','TradeSkillCreateButton','TradeSkillInputBox'})do
 CreateFrame('Frame',name,craft)
end
TradeSkillDetailScrollChildFrame:SetHeight(130)
local nativeBar=CreateFrame('Slider','TradeSkillListScrollFrameScrollBar',craft)
nativeBar:SetAlpha(.8)
for _,name in ipairs({'ClassTrainerListScrollFrame','ClassTrainerDetailScrollFrame','ClassTrainerFrameFilterDropDown'})do
 CreateFrame('Frame',name,trainer)
end

local interfaceOn,settings=true,{}
local subscriptions,quotes={},{
 [10]={unitPrice=100,source='Refresh',time=900,coverage='complete'},
 [11]={unitPrice=20},[20]={unitPrice=500},[21]={unitPrice=140},
 [22]={unitPrice=900},[23]={status='empty',unitPrice=800},[24]={unitPrice=1000},[25]={status='stale'},
}
local fee,provenance=.1,'Configured fee'
local vendorBundle=1
local lookups,shopping,tracked=0,nil,{}
local P={
 Key=function(item)return item.id and tostring(item.id)or item.name end,
 Get=function(item,maxAge)
  assert(maxAge==86400)
  lookups=lookups+1
  return quotes[item.id]
 end,
 GetVendor=function(item)
  if item.id==11 then return {unitPrice=10,source='Vendor',unlimited=true,stock=-1,bundle=vendorBundle}end
  if item.id==10 then return {unitPrice=2,source='Vendor',unlimited=false,stock=1}end
 end,
 Cut=function()return fee,provenance end,
 Subscribe=function(owner,callback)assert(not subscriptions[owner]);subscriptions[owner]=callback end,
 Unsubscribe=function(owner)assert(subscriptions[owner]);subscriptions[owner]=nil end,
}
local function notify()
 for owner,callback in pairs(subscriptions)do callback(owner)end
end
local schema={sections={{id='professions',fields={{type='action'}}}}}
local resetCalls=0
EpochModsStormscion={
 Interface={Professions={states={professions={owned=true},trainers={owned=true}},ApplySettings=noop},
  ResetProfessions=function()resetCalls=resetCalls+1 end},
 ModuleEnabled=function()return interfaceOn end,Settings=function()return settings end,
 Client=containers,
 CPA={schemas={interface=schema}},
 MarketPrices=P,ProfessionRecipes={[202]={{3931,202,20,20,8,1,0,0,0,10,3,11,3}}},
 ProfessionMinimumCraftYield={[3931]=1},
 Disenchant={
  Value=function(item)if itemID(item)==20 then return {net=76,cutSource='Estimated AH fee'}end end,
 },
 AuctionHouse={
  TrackRecipePrices=function(items)
   local seen={}
   for _,item in ipairs(items)do
    assert(not seen[item.id]);seen[item.id]=true;tracked[item.id]=true
   end
  end,
  OpenShoppingItems=function(items,label)shopping={items=items,label=label};return true end,
 },
}
EpochModsStormscionDB={}
dofile('cpa-common.lua')
dofile('epoch-mods-ui-search.lua')
dofile('epoch-mods-toolbar.lua')
dofile('epoch-mods-profession-browser.lua')
local E=EpochModsStormscion
local apply=E.Interface.Professions.ApplySettings
assert(schema.sections[1].fields[1].key=='professionPricing')
apply()
craft.selectedSkill=2
craft:Show()
tick()
assert(entries()[1].header and entries()[2].result.cost==330 and entries()[2].result.profit==570)
assert(entries()[2].result.yield==2 and entries()[2].selected)
assert(entries()[2].result.breakEven==184 and entries()[2].result.minProfit==120 and entries()[2].result.maxProfit==1020)
assert(entries()[3].result.saleReason=='Service · sale unknown')
assert(nativeBar:GetAlpha()==0 and not nativeBar:IsMouseEnabled())
visibleText(craft,'Est. disenchant value / item 76c · est. AH net')
local function hoverSummary()
 local row=button(craft,'Buy missing mats').parent.summary
 row.scripts.OnEnter(row)
 return table.concat(GameTooltip.lines,' ')
end
local box
for _,f in ipairs(frames)do if f.parent==craft and f.searchIcon then box=f end end
assert(box and box.template=='InputBoxTemplate' and box.height==20 and box.placeholder:IsShown())
box:SetText('variable');tick();assert(box.clearButton:IsShown()and not box.placeholder:IsShown())
click(box.clearButton);assert(box:GetText()=='' and box.placeholder:IsShown())
local panel=button(craft,'Buy missing mats').parent
assert(panel:GetHeight()<100 and panel.parent.product.statPadding>0,'separate stats card follows a compact summary')
local summaryTrim,productTrim=panel.stormTrim,panel.parent.product.stormTrim
assert(panel.uiRole=='inset'and panel.parent.product.uiRole=='inset'and #summaryTrim==12 and #productTrim==12)
assert(summaryTrim~=productTrim and panel.parent.product:IsVisible())
visibleText(craft,'Materials  0/2 ready')
visibleText(craft,'AH 200c')
local info=hoverSummary()
assert(info:find('Item 10 = 1 / 3')and info:find('AH 100c each · 300c for 3')and info:find('Vendor buy 10c each · 30c for 3'))
assert(not pcall(visibleText,craft,'Required 3')and not pcall(visibleText,craft,'Visit bank'))
local variableRow=recipeButton('Variable')
variableRow.scripts.OnEnter(variableRow)
local short=table.concat(GameTooltip.lines,' ')
assert(short:find('Est. profit = 570c',1,true)and not short:find('Configured fee',1,true)and not short:find('complete',1,true))
shift=true;fire('MODIFIER_STATE_CHANGED','LSHIFT')
local expanded=table.concat(GameTooltip.lines,' ')
assert(expanded:find('Configured fee',1,true)and expanded:find('Break-even per item',1,true))
assert(expanded:find(' × ',1,true)and not expanded:find('Shift for price details',1,true))
shift=false;fire('MODIFIER_STATE_CHANGED','RSHIFT')
assert(table.concat(GameTooltip.lines,' ')==short,'releasing Shift collapses price details in place')
variableRow.scripts.OnLeave(variableRow)
shift=true;fire('MODIFIER_STATE_CHANGED','RSHIFT')
assert(not GameTooltip:IsShown(),'a recipe left behind does not reopen')
shift=false
assert(variableRow.available.text=='')
craftable=3;fire('BAG_UPDATE',0);assert(recipeButton('Variable').available.text=='[3]')
local tint=recipeButton('Variable').available.color
assert(tint[1]==1 and tint[2]==.5 and tint[3]==.125,'the selected recipe count retains its native difficulty color')
craftable=0;fire('BAG_UPDATE',0);assert(recipeButton('Variable').available.text=='')
click(button(craft,'Buy missing mats'))
assert(shopping.label==variable.name and #shopping.items==1 and shopping.items[1].id==10 and shopping.items[1].quantity==2)
assert(shopping.items[1].targetStock==3)
TradeSkillInputBox.number=2
TradeSkillInputBox.scripts.OnTextChanged(TradeSkillInputBox)
tick()
visibleText(craft,'2 crafts');visibleText(craft,'AH 500c')
click(button(craft,'Buy missing mats'))
assert(shopping.items[1].quantity==5)
assert(shopping.items[1].targetStock==6)
vendorBundle=10
notify();tick()
visibleText(craft,'Vendor 100c')
assert(entries()[2].result.cost==330,'replacement cost uses units consumed')
TradeSkillInputBox.number=1
TradeSkillInputBox.scripts.OnTextChanged(TradeSkillInputBox);tick()
click(button(craft,'Buy missing mats'))
assert(#shopping.items==2 and shopping.items[2].id==11 and shopping.items[2].targetStock==3,
 'cheaper auction units stay on the list when the vendor requires an expensive bundle')
vendorBundle=1
TradeSkillInputBox.number=2
TradeSkillInputBox.scripts.OnTextChanged(TradeSkillInputBox);tick()
bags[10]=6
fire('BAG_UPDATE',0)
assert(not pcall(button,craft,'Buy missing mats'))
bags[10]=1

assert(not pcall(button,craft,'Refresh prices'))
assert(tracked[10]and tracked[20]and not tracked[11])
TradeSkillFrameEditBox:Show()
assert(not TradeSkillFrameEditBox:IsShown())
craftable=123;fire('BAG_UPDATE',0)
click(button(craft,'Sort by estimated material cost'))
assert(recipes[2].open)
local sorted=entries()
assert(sorted[1].recipe.name=='Absent' and sorted[6].recipe.name=='Variable' and sorted[7].recipe.name=='Unknown')
assert(recipeButton('Variable').available.text=='[123]' and recipeButton('Absent').available.text=='')
assert(sorted[1].result.saleReason=='No AH listings')
assert(sorted[2].result.saleReason=='Untradeable')
assert(sorted[5].result.saleReason=='Stale AH data')
assert(sorted[7].result.cost==nil and sorted[7].result.knownCost==10 and sorted[7].result.profit==nil)
click(recipeButton('Unknown'))
assert(sorted[7].costLabel=='' and sorted[7].detail=='')
assert(sorted[2].costLabel=='' and sorted[2].detail=='' and not tracked[24])
assert(tracked[12] and tracked[22])
assert(not pcall(visibleText,craft,'AH price unknown')and not pcall(visibleText,craft,'prices missing'))
assert(hoverSummary():find('Missing prices · 1'))
click(button(craft,'Buy missing mats'))
assert(shopping.label==unknown.name and #shopping.items==1 and shopping.items[1].id==12)
click(recipeButton('Variable'))
click(button(craft,'Sort by estimated profit (* before AH cut)'))
sorted=entries()
assert(sorted[1].recipe.name=='Variable'and sorted[2].recipe.name=='Cheap')
click(button(craft,'Sort by estimated profit (* before AH cut)'))
assert(entries()[1].recipe.name=='Cheap' and entries()[2].recipe.name=='Variable')
click(button(craft,'Restore recipe categories'))
assert(not recipes[2].open and craft.selectedSkill==2)
click(button(craft,'Sort by estimated material cost'))
click(recipeButton('Absent'))
assert(not pcall(visibleText,craft,'Profit unknown'))
click(button(craft,'Restore recipe categories'))
assert(recipes[2].open and rows()[craft.selectedSkill]==absent)
click(recipeButton('Variable'))
CollapseTradeSkillSubClass(5);TradeSkillFrame_Update();tick()

-- A clipped list can return to its very first header with the wheel.
local list=recipeButton('Variable').parent
local height=list:GetHeight()
list:SetHeight(36);list:Refresh(list.entries)
assert(list.rows[1].available.text=='' and list.rows[2].available.text=='[123]')
list.scripts.OnMouseWheel(list,-1)
assert(list.offset>0 and list.rows[2].available.text=='')
list.scripts.OnMouseWheel(list,1)
assert(list.offset==0 and list.rows[1].entry.header and list.rows[2].available.text=='[123]')
craftable=0;fire('BAG_UPDATE',0)
list:SetHeight(height);list:Refresh(list.entries)

-- The catalogue adds just the profit line, only when all inputs are priced.
function UnitRace()end
function UnitClass()end
E.CPA.RegisterEscapeWindow=noop
E.ProfessionMinimumCraftYield[9999]=1
table.insert(E.ProfessionRecipes[202],{9999,202,50,20,5,1,8800,0,0,10,3})
function GameTooltip:GetItem()return 'Pattern',link(8800)end
local function hoverPattern()
 GameTooltip.scripts.OnTooltipCleared(GameTooltip)
 GameTooltip:ClearLines()
 GameTooltip.scripts.OnTooltipSetItem(GameTooltip)
 GameTooltip.scripts.OnTooltipSetItem(GameTooltip)
end
local spellInfo=GetSpellInfo
local sourceSpells={[9980]='Delayed plans',[9981]='Unbound plans',[9982]='Reference trainer',
 [9983]='Live trainer',[9984]='Reused item ID',[9985]='Ambiguous plans',[9986]='Other ambiguous plans',
 [9987]='Offscreen plans'}
function GetSpellInfo(id)return sourceSpells[id]or spellInfo(id)end
function Frame:SetSpellByID(id)self:AddLine(GetSpellInfo(id))end
local function sourceRecipe(spell,rank,flags,plan)
 table.insert(E.ProfessionRecipes[202],{spell,202,rank,0,5,flags,plan,0,0})
end
sourceRecipe(9980,51,0,8801)
sourceRecipe(9981,52,8,8802)
sourceRecipe(9982,53,1,0)
sourceRecipe(9983,54,0,0)
sourceRecipe(9984,55,0,8803)
sourceRecipe(9985,56,0,8804)
sourceRecipe(9986,57,0,8804)
sourceRecipe(9987,58,0,8805)
itemClasses[8800],itemClasses[8801],itemClasses[8802],itemClasses[8804]='Recipe','Recipe','Recipe','Recipe'
itemClasses[8803],itemClasses[8805]='Weapon','Recipe'
itemBindings[8800],itemBindings[8801],itemBindings[8803],itemBindings[8804]=
 ITEM_BIND_ON_PICKUP,ITEM_BIND_ON_EQUIP,ITEM_BIND_ON_PICKUP,ITEM_BIND_ON_EQUIP
itemBindings[8805]=ITEM_BIND_ON_EQUIP
uncached[8801],uncached[8805]=true,true
local trainerInfo,trainerReq=GetTrainerServiceInfo,GetTrainerServiceSkillReq
function GetTrainerServiceInfo()return 'Live trainer',nil,'available'end
function GetTrainerServiceSkillReq()return 'Engineering',54 end
trainer:Show();trainer:Hide()
GetTrainerServiceInfo,GetTrainerServiceSkillReq=trainerInfo,trainerReq

hoverPattern()
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]:find('Est. profit 150c',1,true))
local cached=quotes[20]
quotes[20]=nil
hoverPattern()
assert(#GameTooltip.lines==0)
quotes[20]=cached

local function catalogueRow(label)
 for _,row in ipairs(frames)do
  if row.entry and row.IsVisible and row:IsVisible()and row.entry.label==label then return row end
 end
 error('Missing catalogue row: '..label)
end
local function catalogueTip(row)
 row.scripts.OnEnter(row)
 return table.concat(GameTooltip.lines,' ')
end
local function sourceIcon(row,file)
 assert(row.sourceIcon:IsShown()and row.sourceIcon.width==12)
 assert(row.sourceIcon.texture==[[Interface\Icons\]]..file)
end

local openCatalogue=button(craft,'Unlearned recipes')
openCatalogue.scripts.OnClick(openCatalogue)
local unlearned=catalogueRow('Unlearned gloves')
local catalogue=unlearned.parent
assert(catalogue.uiRole=='inset'and #catalogue.stormTrim==12 and catalogue.parent.uiRole=='window')
local catalogueHeight=catalogue:GetHeight()
catalogue:SetHeight(67);catalogue:Refresh(catalogue.entries)
assert(not bindingScans[8800],'Rendering rows must defer tooltip scans')
tick()
sourceIcon(unlearned,'INV_Scroll_03')
local delayed=catalogueRow('Delayed plans')
sourceIcon(delayed,'INV_Misc_QuestionMark')
local tip=catalogueTip(unlearned)
assert(tip:find('Recipe item binding: Binds when picked up',1,true))
assert(tip:find('Trainer (WotLK reference)',1,true))
assert(tip:find('Est. profit 150c',1,true) and not tip:find('Est. cost',1,true))
unlearned.scripts.OnLeave(unlearned)
local unknownSource=catalogueRow('Unbound plans')
sourceIcon(unknownSource,'INV_Misc_QuestionMark')
assert(catalogueTip(unknownSource):find('Recipe item binding: Unknown',1,true),
 'The reference AH flag does not establish Bind on Equip')
unknownSource.scripts.OnLeave(unknownSource)
assert(catalogueTip(delayed):find('Recipe item binding: Unknown',1,true))
fire('GET_ITEM_INFO_RECEIVED',8801,false)
sourceIcon(delayed,'INV_Misc_QuestionMark')
uncached[8801]=nil;fire('GET_ITEM_INFO_RECEIVED',8801,true)
sourceIcon(delayed,'INV_Misc_Note_01')
assert(table.concat(GameTooltip.lines,' '):find('Recipe item binding: Binds when equipped',1,true))

catalogue.scripts.OnMouseWheel(catalogue,-1);tick()
assert(not bindingScans[8803]and not bindingScans[8804]and not bindingScans[8805])
local referenceTrainer=catalogueRow('Reference trainer')
sourceIcon(referenceTrainer,'INV_Misc_Book_09')
assert(catalogueTip(referenceTrainer):find('Trainer (WotLK reference)',1,true))
local liveTrainer=catalogueRow('Live trainer')
sourceIcon(liveTrainer,'INV_Misc_Book_09')
assert(catalogueTip(liveTrainer):find('Trainer · verified in game',1,true))
sourceIcon(catalogueRow('Reused item ID'),'INV_Misc_QuestionMark')
catalogue.scripts.OnMouseWheel(catalogue,1);tick()
local header=catalogue.rows[1]
assert(header.entry.label=='Armor'and header.sourceIcon and not header.sourceIcon:IsShown())
assert(bindingScans[8800]==1 and bindingScans[8801]==1 and bindingScans[8802]==1)

catalogue:SetHeight(catalogueHeight);catalogue:Refresh(catalogue.entries);tick()
sourceIcon(catalogueRow('Ambiguous plans'),'INV_Misc_QuestionMark')
assert(not bindingScans[8804],'An ambiguous catalogue mapping must not supply binding evidence')
sourceIcon(catalogueRow('Offscreen plans'),'INV_Misc_QuestionMark')
assert(catalogue.events.GET_ITEM_INFO_RECEIVED and not bindingScans[8805])
catalogueTip(catalogueRow('Delayed plans'))
click(openCatalogue)
assert(not GameTooltip:IsShown()and not catalogue.events.GET_ITEM_INFO_RECEIVED and not catalogue.scripts.OnUpdate)
uncached[8805]=nil;fire('GET_ITEM_INFO_RECEIVED',8805,true)
assert(not bindingScans[8805],'A closed catalogue must not scan completed requests')
click(openCatalogue)
sourceIcon(catalogueRow('Offscreen plans'),'INV_Misc_Note_01')
assert(bindingScans[8805]==1)
click(openCatalogue)

ClassTrainerFrame.selectedService=1
trainer:Show()
tick()
local trainingSearch
for _,frame in ipairs(frames)do
 if frame.parent==trainer and frame.kind=='EditBox'and frame.searchIcon then trainingSearch=frame end
end
assert(trainingSearch and trainingSearch.template=='InputBoxTemplate' and trainingSearch.height==20)
visibleText(trainer,'Est. profit 570c')
local trainerDetails
for _,frame in ipairs(frames)do if frame.parent==trainer and frame.reagents then trainerDetails=frame end end
assert(trainerDetails.uiRole=='inset'and #trainerDetails.stormTrim==12 and trainerDetails.product:IsVisible())
visibleText(trainer,'Yield 2 · 10.0% AH cut · Configured fee')
fee=nil
notify();tick()
visibleText(trainer,'Est. profit before AH cut 670c')
visibleText(craft,'Est. profit before AH cut 670c')
assert(entries()[2].detail:find('*6s70c',1,true))
fee,provenance=.1,'Estimated AH fee'
quotes[20].unitPrice=100
local before=lookups
notify();notify();notify()
assert(lookups==before)
tick()
assert(lookups-before<20)
visibleText(craft,'Est. profit -150c')
visibleText(trainer,'10.0% AH cut est.')

-- Settings changes release listeners, restore the native list, and re-enable on a profile using defaults.
settings={professionPricing=false}
apply()
assert(next(subscriptions)==nil and #entries()==0)
assert(nativeBar:GetAlpha()==.8 and nativeBar:IsMouseEnabled())
assert(not panel:IsShown()and panel.parent.product:IsVisible(),'no blank pricing card when pricing is off')
settings={}
apply()
assert(panel.stormTrim==summaryTrim and panel.parent.product.stormTrim==productTrim and panel:IsVisible())
assert(next(subscriptions)~=nil and #entries()>0)
interfaceOn=false
apply()
assert(next(subscriptions)==nil and #entries()==0 and TradeSkillDetailScrollChildFrame:GetHeight()==130)
interfaceOn=true
apply()
trainer:Hide();craft:Hide()
assert(next(subscriptions)==nil)
assert(nativeBar:GetAlpha()==.8 and nativeBar:IsMouseEnabled())
assert(not recipes[2].open)
for _,frame in ipairs(frames)do
 assert(not frame.events.BAG_UPDATE and not frame.events.TRADE_SKILL_UPDATE and not frame.events.GET_ITEM_INFO_RECEIVED)
end
settings.professionPricing=false
settings.inventoryHistory=false
E.Interface.ResetProfessions()
assert(resetCalls==1 and settings.professionPricing==true and settings.inventoryHistory==false)

settings.inventoryHistory=true
craft.selectedSkill=2
TradeSkillInputBox.number=4
bags[10]=3
fire('PLAYER_ENTERING_WORLD')
craft:Show();tick()
assert(hoverSummary():find('Item 10 = 3 / 12')and hoverSummary():find('Buy 9'))
bankOpen,bankStock=true,5
fire('BANKFRAME_OPENED')
visibleText(craft,'5× Item 10')
bankOpen=false
now=now+420
fire('BANKFRAME_CLOSED')
visibleText(craft,'5× Item 10')
assert(hoverSummary():find('Withdraw 5')and hoverSummary():find('Buy 4'))
click(button(craft,'Buy missing mats'))
assert(shopping.items[1].quantity==9 and shopping.items[1].targetStock==12,
 'The AH target uses the live shortfall until a withdrawal reaches the bags')

bankOpen,bankLocked=true,true
fire('BANKFRAME_OPENED')
assert(hoverSummary():find('Buy 9')and not hoverSummary():find('Withdraw'))
assert(not pcall(visibleText,craft,'Withdraw 5'))
bankStock,bags[10],bankLocked=3,5,false
fire('BAG_UPDATE',0)
fire('ITEM_LOCK_CHANGED')
assert(hoverSummary():find('Item 10 = 5 / 12')and hoverSummary():find('Withdraw 3')and hoverSummary():find('Buy 4'))
click(button(craft,'Buy missing mats'))
assert(shopping.items[1].quantity==7 and shopping.items[1].targetStock==12)
settings.inventoryHistory=false
apply()
visibleText(craft,'3× Item 10')
bankOpen=false;fire('BANKFRAME_CLOSED')
assert(hoverSummary():find('Buy 7')and not hoverSummary():find('Withdraw'))
E.MarketJournal={MailCount=function(item)return item.id==10 and 4 or 0 end}
fire('BAG_UPDATE',0);assert(hoverSummary():find('Mail 4')and hoverSummary():find('Buy 3'))
click(button(craft,'Buy missing mats'))
assert(shopping.items[1].quantity==3 and shopping.items[1].targetStock==12)
assert(not pcall(visibleText,craft,'Withdraw 3'))
print('Profession pricing regressions passed')
