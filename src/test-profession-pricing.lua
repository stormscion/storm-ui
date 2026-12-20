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
 if self.search then self.search.onChange(value)end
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
local noop=function()end
for _,method in ipairs({
 'SetPoint','ClearAllPoints','SetAllPoints','SetBackdrop','SetBackdropColor','SetTexture','SetTexCoord',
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
function hooksecurefunc(name,callback)
 local original=assert(_G[name],name)
 _G[name]=function(...)original(...);callback(...)end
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
local function link(id)return '|cffffffff|Hitem:'..id..':0:0:0:0:0:0:0|h[Item '..id..']|h|r'end
local function itemID(value)return type(value)=='number'and value or tonumber(value:match('item:(%d+)'))end
local uncached={}
function GetItemInfo(value)
 local id=itemID(value)
 if id and not uncached[id]then return 'Item '..id,link(id)end
end
function Frame:SetHyperlink(hyperlink)
 self:ClearLines()
 local id=itemID(hyperlink)
 if not id or uncached[id]then return end
 self:AddLine('Item '..id)
 self:AddLine(id==24 and ITEM_BIND_ON_PICKUP or 'Item stats')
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
function time()return 1000 end
function InCombatLockdown()return false end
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
function GetTradeSkillInfo(index)
 local row=rows()[index]
 if row then return row.name,row.spell and 'optimal'or 'header',0,row.open end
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
 UISearch={Attach=function(frame,options)frame.search=options end},CPA={schemas={interface=schema}},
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
visibleText(craft,'Item 10 · 1/3 in bags · AH 100c each')
visibleText(craft,'Item 11 · 0/3 in bags · Vendor 10c each')
visibleText(craft,'Est. buy 200c')
click(button(craft,'Buy missing mats'))
assert(shopping.label==variable.name and #shopping.items==1 and shopping.items[1].id==10 and shopping.items[1].quantity==2)
assert(shopping.items[1].targetStock==3)
TradeSkillInputBox.number=2
TradeSkillInputBox.scripts.OnTextChanged(TradeSkillInputBox)
tick()
visibleText(craft,'2 crafts · Est. buy 500c')
click(button(craft,'Buy missing mats'))
assert(shopping.items[1].quantity==5)
assert(shopping.items[1].targetStock==6)
vendorBundle=10
notify();tick()
visibleText(craft,'Vendor bundles to buy 100c')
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
click(button(craft,'Sort by estimated material cost'))
assert(recipes[2].open)
local sorted=entries()
assert(sorted[1].recipe.name=='Absent' and sorted[6].recipe.name=='Variable' and sorted[7].recipe.name=='Unknown')
assert(sorted[1].result.saleReason=='No AH listings')
assert(sorted[2].result.saleReason=='Untradeable')
assert(sorted[5].result.saleReason=='Stale AH data')
assert(sorted[7].result.cost==nil and sorted[7].result.knownCost==10 and sorted[7].result.profit==nil)
click(recipeButton('Unknown'))
assert(sorted[7].costLabel=='' and sorted[7].detail=='')
assert(sorted[2].costLabel=='' and sorted[2].detail=='' and not tracked[24])
assert(tracked[12] and tracked[22])
visibleText(craft,'AH price unknown')
visibleText(craft,'1 AH prices missing')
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
list.scripts.OnMouseWheel(list,-1)
assert(list.offset>0)
list.scripts.OnMouseWheel(list,1)
assert(list.offset==0 and list.rows[1].entry.header)
list:SetHeight(height);list:Refresh(list.entries)

-- The catalogue adds just the profit line, only when all inputs are priced.
function UnitRace()end
function UnitClass()end
function Frame:AddDoubleLine(left,right)self:AddLine(left..right)end
E.CPA.SetPanelAppearance=noop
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
hoverPattern()
assert(#GameTooltip.lines==1 and GameTooltip.lines[1]:find('Est. profit 150c',1,true))
local cached=quotes[20]
quotes[20]=nil
hoverPattern()
assert(#GameTooltip.lines==0)
quotes[20]=cached
click(button(craft,'Unlearned recipes'))
local unlearned
for _,row in ipairs(frames)do
 if row.entry and row.entry.label=='Unlearned gloves'then unlearned=row end
end
assert(unlearned);unlearned.scripts.OnEnter(unlearned)
local tip=table.concat(GameTooltip.lines,' ')
assert(tip:find('Est. profit 150c',1,true) and not tip:find('Est. cost',1,true))
unlearned.scripts.OnLeave(unlearned)
click(button(craft,'Unlearned recipes'))

ClassTrainerFrame.selectedService=1
trainer:Show()
tick()
local trainingSearch
for _,frame in ipairs(frames)do
 if frame.parent==trainer and frame.kind=='EditBox'and frame.search then trainingSearch=frame end
end
assert(trainingSearch and trainingSearch.template=='InputBoxTemplate' and trainingSearch.height==20)
visibleText(trainer,'Est. profit 570c')
visibleText(trainer,'Yield 2 · 10.0% AH cut · Configured fee')
fee=nil
notify();tick()
visibleText(trainer,'Est. profit before AH cut 670c')
visibleText(craft,'AH cut unverified · before cut')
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
settings={}
apply()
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
E.Interface.ResetProfessions()
assert(resetCalls==1 and settings.professionPricing==true)
print('Profession pricing regressions passed')
