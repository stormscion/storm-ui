local function noop()end
local function unexpected()error('One Bag must only move the display')end
local function equal(actual,expected,message)
 assert(actual==expected,(message or 'unexpected value')..': '..tostring(actual)..' ~= '..tostring(expected))
end
local Widget={}
Widget.__index=Widget
local driver,overlay
function CreateFrame(kind,name,parent)
 local frame=setmetatable({name=name,parent=parent,shown=true,scale=1,level=1,strata='MEDIUM',
  points={},scripts={},hooks={},events={},alpha=1,width=36,height=36,mouse=true},Widget)
 if name then _G[name]=frame end
 if kind=='Button'and parent and parent.nativeClick then overlay=frame end
 if not driver then driver=frame end
 return frame
end
function Widget:GetName()return self.name end
function Widget:SetParent(parent)self.parent=parent end
function Widget:GetText()return self.text or ''end
function Widget:GetScript(name)return self.scripts[name]end
function Widget:GetParent()return self.parent end
function Widget:GetID()return self.id end
function Widget:SetID(id)self.id=id end
function Widget:IsShown()return self.shown end
function Widget:IsProtected()return false end
function Widget:GetScale()return self.scale end
function Widget:SetScale(scale)self.scale=scale end
function Widget:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end
function Widget:GetAlpha()return self.alpha end
function Widget:SetAlpha(alpha)self.alpha=alpha end
function Widget:StartMoving()self.moving=true end
function Widget:StopMovingOrSizing()self.moving=nil end
function Widget:IsMouseEnabled()return self.mouse end
function Widget:EnableMouse(mouse)self.mouse=mouse end
function Widget:GetFrameLevel()return self.level end
function Widget:SetFrameLevel(level)self.level=level end
function Widget:GetFrameStrata()return self.strata end
function Widget:SetFrameStrata(strata)self.strata=strata end
function Widget:GetWidth()return self.width end
function Widget:GetHeight()return self.height end
function Widget:SetSize(w,h)self.width,self.height=w,h end
function Widget:SetWidth(w)self.width=w end
function Widget:SetHeight(h)self.height=h end
function Widget:GetTexture()return self.texture end
function Widget:SetTexture(texture)self.texture=texture end
function Widget:SetGradientAlpha(...)self.gradient={...}end
function Widget:CreateTexture()
 local t=CreateFrame('Texture',nil,self)
 self.textures=self.textures or {};self.textures[#self.textures+1]=t
 return t
end
function Widget:SetVertexColor(...)self.tint={...}end
function Widget:SetTexCoord(...)self.uv={...}end
Widget.CreateFontString=Widget.CreateTexture
function Widget:GetStringWidth()return #self.text*self.fontSize*.5 end
function Widget:SetText(value)
 if self.parent and self.parent.header and self.parent.label==self then
  assert(self.fontSize,'category text needs a font before the first SetText')
 end
 self.text=value
 if self.scripts.OnTextChanged then self:Run('OnTextChanged')end
end
function Widget:GetNormalTexture()return self.face end
function Widget:SetNormalTexture(texture)self.face=self:CreateTexture();self.face:SetTexture(texture)end
function Widget:GetPoint(i)
 local point=self.points[i or 1]
 if point then return unpack(point)end
end
function Widget:GetNumPoints()return #self.points end
function Widget:ClearAllPoints()self.points={}end
function Widget:SetPoint(point,relative,anchor,x,y)
 for i,p in ipairs(self.points)do
  if p[1]==point then self.points[i]={point,relative,anchor,x,y};return end
 end
 self.points[#self.points+1]={point,relative,anchor,x,y}
end
local function anchor(point,w,h)
 return point:find('LEFT')and 0 or point:find('RIGHT')and w or w/2,
  point:find('BOTTOM')and 0 or point:find('TOP')and h or h/2
end
function Widget:GetRect()
 local scale=self:GetEffectiveScale()
 local w,h=self.width,self.height
 local point,relative,target,x,y=self:GetPoint()
 if not point then return 0,0,w,h end
 local l,b,rw,rh=relative:GetRect()
 local relativeScale=relative:GetEffectiveScale()/scale
 local ax,ay=anchor(target,rw,rh)
 local ox,oy=anchor(point,w,h)
 return (l+ax)*relativeScale+(x or 0)-ox,(b+ay)*relativeScale+(y or 0)-oy,w,h
end
function Widget:SetScript(name,fn)
 assert(not (self.nativeClick and name=='OnClick'),'replaced native OnClick on '..tostring(self.name))
 self.scripts[name]=fn
end
function Widget:HookScript(name,fn)
 assert(not (self.nativeClick and name=='OnClick'),'hooked native OnClick')
 self.hooks[name]=self.hooks[name]or {}
 table.insert(self.hooks[name],fn)
end
function Widget:Run(name,...)
 if self.scripts[name]then self.scripts[name](self,...)end
 for _,fn in ipairs(self.hooks[name]or {})do fn(self,...)end
end
function Widget:Show()if not self.shown then self.shown=true;self:Run('OnShow')end end
function Widget:Hide()if self.shown then self.shown=false;self:Run('OnHide')end end
function Widget:RegisterEvent(event)self.events[event]=true end
function Widget:UnregisterEvent(event)self.events[event]=nil end
function Widget:UnregisterAllEvents()wipe(self.events)end
function Widget:SetTextColor(...)self.color={...}end
function Widget:SetAllPoints(target)self.cover=target end
for _,name in ipairs({'SetJustifyH','SetClampedToScreen',
 'SetMovable','SetDontSavePosition','RegisterForDrag','RegisterForClicks','SetHighlightTexture',
 'Enable','Disable','SetWordWrap','SetBackdrop','SetBackdropBorderColor','SetAutoFocus','SetTextInsets','ClearFocus'})do Widget[name]=noop end
function hooksecurefunc(name,fn)
 local original=_G[name]
 _G[name]=function(...)original(...);fn(...)end
end
function wipe(t)for key in pairs(t)do t[key]=nil end end

UIParent=CreateFrame('Frame','UIParent');UIParent:SetSize(1280,800)
driver=nil
BankFrame=CreateFrame('Frame','BankFrame',UIParent)
BankFrame:SetSize(380,420);BankFrame:SetPoint('TOPLEFT',UIParent,'TOPLEFT',10,-90)
BankFrame:Hide()
StackSplitFrame=CreateFrame('Frame','StackSplitFrame',UIParent);StackSplitFrame:Hide()
NUM_BANKGENERIC_SLOTS=4
local function nativeSlot(parent,name,id)
 local button=CreateFrame('Button',name,parent)
 button:SetID(id);button:SetPoint('TOPLEFT',parent,'TOPLEFT',15+id*40,-75)
 button:SetNormalTexture('native-slot')
 button:SetScript('OnClick',function(self)self.nativeClicks=(self.nativeClicks or 0)+1 end)
 button.nativeClick=button:GetScript('OnClick')
 return button
end
for i=1,NUM_BANKGENERIC_SLOTS do nativeSlot(BankFrame,'BankFrameItem'..i,i)end
local purchase=nativeSlot(BankFrame,'BankFramePurchaseInfo',1)
local equipment=nativeSlot(BankFrame,'BankFrameBag1',5)
local bankChildren={purchase,equipment}
for i=1,NUM_BANKGENERIC_SLOTS do bankChildren[#bankChildren+1]=_G['BankFrameItem'..i]end
for i=2,7 do bankChildren[#bankChildren+1]=nativeSlot(BankFrame,'BankFrameBag'..i,i+4)end
local bankBackground=BankFrame:CreateTexture();bankBackground:SetAlpha(.67)
BankFramePurchaseButton=nativeSlot(purchase,'BankFramePurchaseButton',0)
BankFrameMoneyFrame=CreateFrame('Frame','BankFrameMoneyFrame',BankFrame)
BankFrameMoneyFrame:SetPoint('BOTTOMRIGHT',BankFrame,'BOTTOMRIGHT',-12,10)
bankChildren[#bankChildren+1]=BankFrameMoneyFrame
function BankFrame:GetChildren()return unpack(bankChildren)end
function BankFrame:GetRegions()return bankBackground end
local purchasedSlots,prompts=3,0
function GetNumBankSlots()return purchasedSlots,purchasedSlots==7 end
function GetBankSlotCost(n)assert(n==purchasedSlots);return 10000*n end
function StaticPopup_Show(kind)assert(kind=='CONFIRM_BUY_BANK_SLOT');prompts=prompts+1 end
function HideUIPanel(frame)assert(frame==BankFrame);frame:Hide()end
local containers={}
for i=1,5 do
 local frame=CreateFrame('Frame','ContainerFrame'..i,UIParent)
 frame:Hide();frame:SetScale(.8)
 for slot=1,6 do nativeSlot(frame,frame.name..'Item'..slot,slot):Hide()end
 nativeSlot(frame,frame.name..'CloseButton',0)
 containers[i]=frame
end
driver=nil
KEYRING_CONTAINER=-2
local sizes={[0]=3,[-1]=NUM_BANKGENERIC_SLOTS,[5]=3,[7]=2,[-2]=8}
local items={[0]={},[-1]={6948,11,21},[5]={12,22},[7]={31}}
items[-2]={[2]=61,[7]=62}
local function coordinates(widget)return {widget:GetPoint()}end
local function samePoint(widget,point)
 local actual=coordinates(widget)
 for i=1,5 do equal(actual[i],point[i],widget.name)end
end
local function absoluteRect(frame)
 local l,b,w,h=frame:GetRect()
 local scale=frame:GetEffectiveScale()
 return l*scale,b*scale,(l+w)*scale,(b+h)*scale
end
local function disjoint(a,b)
 local al,ab,ar,at=absoluteRect(a)
 local bl,bb,br,bt=absoluteRect(b)
 return ar<=bl or br<=al or at<=bb or bt<=ab
end
function GetContainerNumSlots(id)return sizes[id]or 0 end
local backpackFree
function GetContainerNumFreeSlots(id)return id==0 and backpackFree or GetContainerNumSlots(id),0 end
function GetContainerItemLink(id,slot)
 local item=items[id]and items[id][slot]
 if item then return 'item:'..item end
end
function GetContainerItemInfo(id,slot)
 if GetContainerItemLink(id,slot)then return 'icon',3 end
end
function GetItemInfo(link)
 local id=tonumber(link:match('%d+'))
 local class,sub='misc',''
 if id==21 or id==22 then class,sub='profession',id==21 and 'Cloth'or'Herbs' end
 return link,link,1,1,1,class,sub,nil,'',nil,1
end
function IsBagOpen(id)
 for i,frame in ipairs(containers)do if frame:IsShown()and frame.id==id then return i end end
end
function ContainerFrame_GenerateFrame(frame,size,id)
 frame.size=size;frame:SetID(id)
 for i=1,6 do
  local button=_G[frame.name..'Item'..i]
  if i<=size then button:SetID(size+1-i);button:Show()else button:Hide()end
 end
 frame:Show()
 updateContainerFrameAnchors()
end
function OpenBag(id)
 if IsBagOpen(id)then return end
 for _,frame in ipairs(containers)do
  if not frame:IsShown()then ContainerFrame_GenerateFrame(frame,sizes[id],id);return end
 end
 error('out of native frames')
end
function CloseBag(id)
 local i=IsBagOpen(id)
 if i then containers[i]:Hide();updateContainerFrameAnchors()end
end
function updateContainerFrameAnchors()end
function ContainerFrame_Update()end
local combat=false
function InCombatLockdown()return combat end
function GetScreenWidth()return UIParent.width end
function GetScreenHeight()return UIParent.height end
function GetInventorySlotInfo()return 1,'empty' end
function GetInventoryItemLink(_,id)if id>=68 and (sizes[id-63]or 0)>0 then return 'item:'..id end end
function GetInventoryItemTexture(_,id)return 'inventory:'..id end
function UnitIsDeadOrGhost()return false end
function ContainerIDToInventoryID(id)return 19+id end
SetPortraitToTexture,SetBagPortraitTexture=noop,noop
local cursor
function GetCursorInfo()return cursor end
PickupContainerItem,UseContainerItem,SplitContainerItem=unexpected,unexpected,unexpected
local menu,menuLabels,ctrl,shift,alt,focus,preview
function IsControlKeyDown()return ctrl end
function IsShiftKeyDown()return shift end
function IsAltKeyDown()return alt end
function GetMouseFocus()return focus end
function IsModifiedClick(action)return action=='DRESSUP'and ctrl end
function DressUpItemLink(link)preview=link end
function UIDropDownMenu_CreateInfo()return {}end
function UIDropDownMenu_AddButton(info)menu[info.text]=info.func;menuLabels[info.text]=true end
function UIDropDownMenu_Initialize(frame,fn)frame.initialize=fn end
function ToggleDropDownMenu(_,_,frame)menu,menuLabels={},{};frame.initialize(frame,1)end

local settings={enabled=false,columns=8}
local cfg={unified=settings}
EpochModsStormscion={
 Settings=function()return cfg end,ModuleEnabled=function()return true end,
 CreateToolbarButton=function(parent)return CreateFrame('Button',nil,parent)end,
 CPA={schemas={bags={sections={}}},IsClientFlag=function(v)return v==1 or v==true end,SetBagPanelAppearance=noop,SetBagInsetAppearance=noop,
  SetBagBackgroundOpacity=noop,Font=function(label,size)label.fontSize=size end},
 GearRack={BagSetName=function(link)return ({[11]='Raid',[12]='PvP'})[tonumber(link:match('%d+'))]end},
 Bags={ApplySettings=noop,BackgroundOpacity=function()return 100 end,RefreshItemClasses=noop,
  Classify=function(_,class)return class end,Subgroup=noop,ItemLess=function(a,b)return a.id<b.id end,
  BagInventoryID=function(id)return id>4 and 63+id or 19+id end,
  UnifiedBagOrder=function(config,bank)
   if not bank then return {0,1,2,3,4}end
   local order={-1}
   for i=1,purchasedSlots do order[i+1]=config.bankBagOrder and config.bankBagOrder[i]or i+4 end
   return order
  end,Organize=unexpected,OrganizeBank=unexpected,MerchantActionsPending=function()return false end,
  IsOrganizing=function()return false end},
}
-- Use the production trim while keeping this fixture's other UI adapters.
local bagCPA=EpochModsStormscion.CPA
EpochModsStormscion.CPA={}
dofile('cpa-common.lua')
bagCPA.GradientBorder=EpochModsStormscion.CPA.GradientBorder
EpochModsStormscion.CPA=bagCPA
driver=nil
dofile('epoch-mods-unified-bags.lua')
local B=EpochModsStormscion.Bags
local function fire(event,...)
 if driver.events[event]then driver:Run('OnEvent',event,...)end
end
local function refresh()
 for _=1,4 do
  if not driver.scripts.OnUpdate then return end
  driver:Run('OnUpdate',.1)
 end
 assert(not driver.scripts.OnUpdate,'refresh must settle')
end
local function bagButton(bag,slot)
 local frame=containers[assert(IsBagOpen(bag))]
 return _G[frame.name..'Item'..(frame.size+1-slot)],frame
end
local function categoryNames(panel)
 local bounds={}
 local names={}
 for _,heading in ipairs(panel.headings)do if heading:IsShown()then
  assert(heading:GetHeight()>=48 and not heading:IsMouseEnabled())
  local corner,parent,anchor,inset,offset=heading.label:GetPoint()
  if heading.label.text=='Travel'then assert(heading.label.fontSize==12,'Travel fits at normal heading size')end
  assert(corner=='BOTTOMLEFT'and parent==heading and anchor=='TOPLEFT'and inset==8 and offset>0)
  local caps,halves={},{}
  for _,t in ipairs(heading.textures)do
   if t.uv then
    local corner,parent,_,x,y=t:GetPoint()
    assert(parent==heading and t.texture==[[Interface\Tooltips\UI-Tooltip-Border]])
    if not t.gradient then
     assert(t.width==9 and t.height==9 and t.tint[4]==1 and x==0 and y==0)
     assert((t.uv[1]>t.uv[2])==(corner:find('RIGHT')~=nil))
     assert((t.uv[3]>t.uv[4])==(corner:find('BOTTOM')~=nil))
     caps[corner]=t
    else
     local cap=assert(caps[corner])
     local _,_,mid,dx,dy=t:GetPoint(2)
     local horizontal=mid=='TOP'or mid=='BOTTOM'
     assert(corner:find(mid)and dx==0 and dy==0)
     if horizontal then
      assert(t.height==cap.height and math.abs(x)==cap.width and y==0)
      assert(t.uv[3]==cap.uv[3]and t.uv[4]==cap.uv[4]and t.uv[1]==math.max(cap.uv[1],cap.uv[2]))
     else
      assert(t.width==cap.width and math.abs(y)==cap.height and x==0)
      assert(t.uv[1]==cap.uv[1]and t.uv[2]==cap.uv[2]and t.uv[3]==math.max(cap.uv[3],cap.uv[4]))
     end
     local gradient=t.gradient
     assert(gradient[1]==(horizontal and 'HORIZONTAL'or 'VERTICAL'))
     local forward=(horizontal and x or y)>0
     for i=1,4 do assert(gradient[(forward and 1 or 5)+i]==cap.tint[i])end
     assert(gradient[forward and 9 or 5]<.5)
     halves[mid]=(halves[mid]or 0)+1
    end
   end
  end
  assert(caps.TOPLEFT and caps.TOPRIGHT and caps.BOTTOMLEFT and caps.BOTTOMRIGHT)
  assert(halves.TOP==2 and halves.BOTTOM==2 and halves.LEFT==2 and halves.RIGHT==2)
  local _,_,_,x,y=heading:GetPoint()
  for _,b in ipairs(bounds)do
   assert(x>=b.right+4 or -y>=b.bottom+22,'leave room for the label and gutter')
  end
  bounds[#bounds+1]={right=x+heading.width,bottom=heading.height-y}
  names[heading.label.text]=true
 end end
 return names
end

local base=BankFrameItem1
local basePoint,baseClick=coordinates(base),base.scripts.OnClick
local purchasePoint,equipmentPoint=coordinates(purchase),coordinates(equipment)
fire('PLAYER_LOGIN')
BankFrame:Show();OpenBag(5);fire('BANKFRAME_OPENED');refresh()
assert(not StormUIUnifiedBank and not IsBagOpen(7))
samePoint(base,basePoint)
local extra,native=bagButton(5,1)
local extraPoint,extraClick=coordinates(extra),extra.scripts.OnClick
local nativeClose=_G[native.name..'CloseButton']
OpenBag(0)
local backpack=containers[IsBagOpen(0)]
local money=CreateFrame('Frame',backpack.name..'MoneyFrame',backpack)
money:SetSize(128,13);money:SetPoint('TOPRIGHT',backpack,'TOPRIGHT',-2,-216)
local moneyPoint=coordinates(money)
BackpackTokenFrame=CreateFrame('Frame','BackpackTokenFrame',money)
BackpackTokenFrame:SetSize(128,13);BackpackTokenFrame:Hide()
settings.enabled=true;B.ApplySettings();refresh()
local f=StormUIUnifiedBank
local pack=B.Unified.frame
pack.count:SetHeight(pack.count.fontSize)
assert(f:IsShown()and pack:IsShown())
local function checkFooter()
 local _,bottom=absoluteRect(pack)
 local _,trayBottom=absoluteRect(pack.tray)
 local _,countBottom,_,countTop=absoluteRect(pack.count)
 local _,moneyBottom,_,moneyTop=absoluteRect(money)
 local center=(countBottom+countTop)/2
 assert(math.abs(center-(moneyBottom+moneyTop)/2)<.001,'free slots and money share a centerline')
 assert(math.abs(money:GetEffectiveScale()-pack:GetEffectiveScale())<.001,'money follows the bag scale')
 if BackpackTokenFrame:IsShown()then
  local _,tokensBottom,_,tokensTop=absoluteRect(BackpackTokenFrame)
  assert(tokensBottom>=moneyTop and tokensTop<=trayBottom,'watched tokens fit above the readouts')
 else
  assert(math.abs(center-(bottom+trayBottom)/2)<.001,'readouts are centered between the tray and bag edge')
 end
 assert(disjoint(f,pack),'bank and carried grids should fit together')
 assert(not BankFrame:IsMouseEnabled()and bankBackground:GetAlpha()==0 and not disjoint(f,BankFrame))
 return (center-bottom)/pack:GetEffectiveScale()
end
local footerCenter=checkFooter()
settings.scale=75;B.ApplySettings();refresh()
equal(pack:GetScale(),.75)
checkFooter()
f:Run('OnDragStart');assert(f.moving)
f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',104,-112)
fire('DISPLAY_SIZE_CHANGED');refresh()
f:Run('OnDragStop');refresh()
assert(not f.moving and math.abs(settings.bankPosition.x-78)<.001 and math.abs(settings.bankPosition.y+84)<.001 and not settings.position)
local movedLeft,_,_,movedTop=absoluteRect(f)
assert(math.abs(movedLeft-78)<.001 and math.abs(movedTop-716)<.001)
do
 local savedCreate,savedCursor,savedTip=CreateFrame,GetCursorPosition,GameTooltip
 local helper,x,y
 function CreateFrame(...)helper=savedCreate(...);return helper end
 function GetCursorPosition()return x,y end
 local tip={rows={},Show=noop}
 function tip:SetOwner(o)self.owner=o end
 function tip:IsOwned(o)return self.owner==o end
 function tip:SetText(t)self.heading=t;self.rows={}end
 function tip:AddDoubleLine(k,v)self.rows[k]=v end
 function tip:Hide()self.owner=nil end
 GameTooltip=tip
 local function hover(frame)
  local title=assert(frame.stormBagTitle)
  title:Show()
  local l,b,w,h=title:GetRect()
  local scale=frame:GetEffectiveScale()
  x,y=(l+w/2)*scale,(b+h/2)*scale
  focus=frame
  frame:Run('OnEnter');helper:Run('OnUpdate',.06)
  assert(tip.owner==frame)
 end
 local drag=pack:GetScript('OnDragStart')
 local before=pack.title:IsShown()
 hover(pack)
 CreateFrame=savedCreate
 assert(tip.rows['Alt + right-click']and not tip.rows['Ctrl + right-click']and tip.rows['Right-click bag icon'])
 x=x+1000;helper:Run('OnUpdate',.06);assert(not tip.owner)
 pack:Run('OnLeave');assert(not helper:GetScript('OnUpdate'))
 settings.categories=true
 hover(pack);assert(tip.rows['Ctrl + right-click']and tip.rows['Right-click heading'])
 tip.owner=extra;pack:Run('OnLeave');assert(tip.owner==extra,'do not close an item tooltip')
 hover(f);assert(tip.heading=='Bank shortcuts'and not tip.rows['Alt + right-click']and tip.rows['Ctrl + right-click'])
 f:Run('OnLeave')
 combat=true;hover(pack);assert(not tip.rows['Ctrl + right-click']);combat=false
 pack:Run('OnLeave');pack.title:Hide()
 pack.bagIcons[0]:Run('OnEnter');assert(tip.rows['Alt + right-click'],'compact title fallback')
 pack.bagIcons[0]:Run('OnLeave')
 if before then pack.title:Show()end
 assert(drag==pack:GetScript('OnDragStart'))
 settings.categories=false
 local separate=CreateFrame('Frame',nil,UIParent);separate:SetID(0)
 local label=separate:CreateFontString()
 B.Unified.BindTitle(separate,label);B.Unified.BindTitle(separate,label)
 hover(separate)
 assert(#separate.hooks.OnEnter==1 and tip.rows['Click portrait']and tip.rows['Alt + right-click'])
 separate:Hide();assert(not tip.owner and not helper:GetScript('OnUpdate'))
 separate:SetID(5);separate:Show();hover(separate)
 assert(not tip.rows['Alt + right-click']and not tip.rows['Click portrait']and tip.rows['Right-click item'])
 separate:Run('OnLeave');focus=nil
 CreateFrame,GetCursorPosition,GameTooltip=savedCreate,savedCursor,savedTip
end
BackpackTokenFrame:Show();fire('DISPLAY_SIZE_CHANGED');refresh()
assert(math.abs(checkFooter()-footerCenter)<.001,'watched tokens keep the readout row in place')
BackpackTokenFrame:Hide()
settings.scale=nil;B.ApplySettings();refresh()
local scaledLeft,_,_,scaledTop=absoluteRect(f)
assert(math.abs(scaledLeft-78)<.001 and math.abs(scaledTop-716)<.001,'bank title stays put when scale changes')
samePoint(purchase,purchasePoint);samePoint(equipment,equipmentPoint)
assert(purchase:GetAlpha()==0 and equipment:GetAlpha()==0 and not purchase:IsMouseEnabled()and not equipment:IsMouseEnabled())
assert(not BankFramePurchaseButton:IsMouseEnabled()and BankFrameBag7:GetAlpha()==0)
assert(select(2,BankFrameMoneyFrame:GetPoint())==f and f.count.text=='9 / 9 free')
assert(f.bagIcons[5].art.texture=='inventory:68'and not f.bagIcons[6].locked and f.bagIcons[8].locked)
assert(f.purchase:IsShown()and f.purchase.text:find('30000c',1,true)and disjoint(f.bagIcons[11],f.purchase))
f.purchase:Run('OnClick');f.bagIcons[8]:Run('OnClick','LeftButton');equal(prompts,2)
purchasedSlots=7;fire('PLAYERBANKBAGSLOTS_CHANGED');refresh()
assert(not f.purchase:IsShown()and not f.bagIcons[11].locked)
f.purchase:Run('OnClick');equal(prompts,2)
purchasedSlots=3;fire('PLAYERBANKBAGSLOTS_CHANGED');refresh()
f.bagIcons[5]:Run('OnClick','RightButton')
assert(menu['Remove bag']and menu['Empty contents'])
assert(f.sort:IsShown())
equal(base:GetParent(),BankFrame);equal(base:GetID(),1);equal(base.scripts.OnClick,baseClick)
equal(extra:GetParent(),native);equal(native:GetID(),5);equal(extra:GetID(),1);equal(extra.scripts.OnClick,extraClick)
equal(base:GetFrameStrata(),f:GetFrameStrata());assert(base:GetFrameLevel()>f:GetFrameLevel())
equal(native:GetFrameStrata(),f:GetFrameStrata());assert(native:GetFrameLevel()>f:GetFrameLevel())
assert(not native:IsMouseEnabled()and not nativeClose:IsMouseEnabled()and nativeClose:GetAlpha()==0)
local _,baseAnchor,_,baseX,baseY=base:GetPoint()
local _,extraAnchor,_,extraX,extraY=extra:GetPoint()
local _,lastAnchor,_,lastX=bagButton(7,1):GetPoint()
equal(baseAnchor,f);equal(extraAnchor,f);equal(lastAnchor,f)
equal(extraX,baseX+NUM_BANKGENERIC_SLOTS*40);equal(extraY,baseY);assert(lastX>extraX)
ContainerFrame_Update(native)

settings.categories=true;settings.splitSets=true;settings.splitMaterials=true;settings.alignedRows=true
B.ApplySettings();refresh()
assert(not f.sort:IsShown()and not pack.sort:IsShown())
assert(pack.keychain:IsShown()and not settings.showKeys and not categoryNames(pack).Keys)
local capacity=pack.count.text
assert(pack.count.color[2]==.67)
backpackFree=0;fire('BAG_UPDATE',0)
assert(pack.count.color[2]==.32)
backpackFree=nil;fire('BAG_UPDATE',0)
assert(pack.count.text==capacity)
local _,_,_,keyLeft=pack.keychain:GetPoint()
assert(keyLeft+pack.keychain:GetWidth()+8<=pack:GetWidth()-pack.searchRight-120)
pack.keychain:Run('OnClick');refresh()
assert(settings.showKeys and categoryNames(pack).Keys and not categoryNames(f).Keys)
assert(#pack.keys==2 and pack.keys[1]:GetID()==2 and pack.keys[2]:GetID()==7)
assert(pack.count.text==capacity and pack.keys[1].quantity.text==3)
items[-2][2]=nil;fire('BAG_UPDATE',-2);refresh()
assert(pack.keys[1]:GetID()==7 and not pack.keys[2]:IsShown())
pack.keychain:Run('OnClick');refresh()
assert(not settings.showKeys and not pack.keys[1]:IsShown()and not categoryNames(pack).Keys)
local section=BankFrameItem1.stormSection
assert(section and section:GetAlpha()<1)
BankFrameItem1:Run('OnEnter');assert(section:GetAlpha()==1)
BankFrameItem1:Run('OnLeave');assert(section:GetAlpha()<1)
local headings=categoryNames(f)
assert(headings.Travel and headings.Raid and headings.PvP and headings.Cloth and headings.Herbs and headings['New / free'])
do
 local cloth=BankFrameItem3
 local native=cloth.nativeClick
 local before=coordinates(cloth)
 local function modifiers(button,c,s,a)
  focus,ctrl,shift,alt=button,c,s,a
  fire('MODIFIER_STATE_CHANGED')
 end
 local function covered(button)
  return overlay and overlay:IsShown()and overlay:GetParent()==button and overlay.cover==button
 end
 local function assign(button)
  modifiers(button,true,0,0)
  assert(covered(button)and button:GetScript('OnClick')==button.nativeClick)
  overlay:Run('OnClick','RightButton')
  modifiers(overlay,0,0,0)
  assert(not overlay:IsShown()and button:GetScript('OnClick')==button.nativeClick)
 end
 -- Medium Warrior's Kit used to reach the native handler through addon Lua.
 local kit=bagButton(0,1)
 items[0][1]=99
 for _,button in ipairs({kit,base,extra})do
  assert(button:GetScript('OnClick')==button.nativeClick and not covered(button))
  button:Run('OnClick','RightButton')
  equal(button.nativeClicks,1,'ordinary use or bank transfer reaches Blizzard once')
 end
 modifiers(kit,1,1,0);assert(not covered(kit))
 modifiers(kit,1,0,1);assert(not covered(kit))
 modifiers(kit,1,0,0);assert(covered(kit))
 local target=overlay
 assert(target:GetFrameLevel()>kit:GetFrameLevel())
 modifiers(overlay,1,1,0);assert(not target:IsShown(),'adding Shift must restore native input')
 modifiers(kit,1,0,0)
 overlay:Run('OnClick','LeftButton')
 assert(preview=='item:99'and kit.nativeClicks==1)
 ctrl=0;overlay:Run('OnClick','RightButton');overlay:Run('OnUpdate',.1)
 assert(kit.nativeClicks==1,'a stale overlay must never forward clicks to Blizzard')
 assert(not overlay:IsShown(),'missed Ctrl release must not leave a click target')
 modifiers(kit,1,0,0)
 local oldMenu=menu
 items[0][1]=100;overlay:Run('OnClick','RightButton')
 assert(menu==oldMenu and not overlay:IsShown()and kit.nativeClicks==1,'ignore a replaced stack')
 items[0][1]=99;modifiers(kit,1,0,0)
 combat=true;fire('PLAYER_REGEN_DISABLED')
 assert(not overlay:IsShown(),'combat must immediately uncover the item')
 modifiers(kit,1,0,0);assert(not covered(kit))
 combat=false;fire('PLAYER_REGEN_ENABLED');refresh()
 modifiers(nil,1,0,0)
 kit:Run('OnEnter');assert(covered(kit),'Ctrl held before entering the slot')
 overlay:Run('OnLeave');assert(not overlay:IsShown())
 cursor='item';modifiers(kit,1,0,0);assert(not covered(kit));cursor=nil
 StackSplitFrame:Show();modifiers(kit,1,0,0);assert(not covered(kit));StackSplitFrame:Hide()
 modifiers(kit,1,0,0);assert(covered(kit))
 kit:EnableMouse(false);B.Unified.UpdateSearchResults(0,1)
 assert(not covered(kit),'filtering an item must uncover its slot immediately')
 modifiers(kit,1,0,0);assert(not covered(kit));kit:EnableMouse(true);B.Unified.UpdateSearchResults()
 assign(kit);assert(menu.Consumables and kit.nativeClicks==1)
 items[0][1]=nil
 assign(extra);assert(menuLabels['Saved gear keeps its set or equipment category.']and extra.nativeClicks==1)
 assign(base)
 assert(menuLabels['The Hearthstone follows the Travel setting.']and not menu.Other)
 assign(BankFrameItem2)
 assert(menuLabels['Saved gear keeps its set or equipment category.']and not menu.Other)
 assign(cloth)
 assert(overlay==target and menuLabels['Current section: Cloth']and menu.Consumables)
 items[-1][3]=22
 menu.Consumables()
 assert(not settings.itemCategories,'A reused slot invalidates the choice')
 items[-1][3]=21
 assign(cloth);menu.Consumables();refresh()
 assert(settings.itemCategories['21']=='consumables'and not cfg.overrides and not cloth.nativeClicks)
 samePoint(cloth,before)
 f.categories:Run('OnClick','RightButton');menu['Regroup now']();refresh()
 assert(categoryNames(f).Consumables and not categoryNames(f).Cloth)
 assert(cloth:GetID()==3 and cloth:GetParent()==BankFrame and items[-1][3]==21)
 cloth:Run('OnClick','RightButton')
 assert(cloth.nativeClicks==1,'Ordinary right-click still reaches the original slot')
 assign(cloth);menu['Reset item category']()
 assert(not settings.itemCategories)
 f.categories:Run('OnClick','RightButton');menu['Regroup now']();refresh()
 assert(categoryNames(f).Cloth and not categoryNames(f).Consumables)
 modifiers(cloth,1,0,0);assert(covered(cloth))
 settings.categories=false
 B.ApplySettings();refresh()
 assert(not overlay:IsShown()and cloth:GetScript('OnClick')==native)
 modifiers(nil,0,0,0)
 settings.categories=true
 B.ApplySettings();refresh()
end
local function headerClick(slot,action)
 local header=slot.stormSection.header
 header:Run('OnClick',action and 'RightButton'or 'LeftButton')
 if action then assert(menu[action],action)()end
 refresh()
end
headerClick(base)
assert(not base:IsShown()and base.stormSection.collapsed and base.stormSection.count:IsShown())
base:Show();assert(not base:IsShown(),'native redraw must not reveal folded items')
assert(not settings.bagSections.folded,'bank folding must be independent')
do
 local E=EpochModsStormscion
 E.FeatureSettings={Initialize=noop,CanOwn=function()return true end,Group=function()return{}end}
 B.QoL={Active=function(key)return key=='search'end}
 local now=0
 function GetTime()return now end
 dofile('epoch-mods-ui-search.lua')
 dofile('epoch-mods-bag-runtime.lua')
 if not ContainerFrame1MoneyFrame then CreateFrame('Frame','ContainerFrame1MoneyFrame',ContainerFrame1)end
 local Q=B.QoL
 Q.ApplySettings();B.ApplySettings();refresh()
 local box=Q.searchBox
 local edits=0
 box:HookScript('OnTextChanged',function()edits=edits+1 end)
 local bankCloth,bankHerbs=BankFrameItem3,bagButton(5,2)
 items[0][1],items[0][2]=21,22
 items[-2][2]=61
 pack.keychain:Run('OnClick');refresh()
 local cloth,clothParent=bagButton(0,1)
 local herbs=bagButton(0,2)
 local firstKey,secondKey=unpack(pack.keys)
 headerClick(firstKey)
 local tracked={box,pack,f,cloth,herbs,bankCloth,bankHerbs,base,firstKey,secondKey}
 local points,sizes={},{}
 for i,widget in ipairs(tracked)do points[i]=coordinates(widget);sizes[i]={absoluteRect(widget)}end
 local function stationary()
  for i=1,3 do
   samePoint(tracked[i],points[i])
   local rect={absoluteRect(tracked[i])}
   for j=1,4 do equal(rect[j],sizes[i][j],'search moved or resized its host')end
  end
 end
 local function only(surface,button,label)
  local headings=categoryNames(surface)
  equal(next(headings),label)
  assert(not next(headings,label))
  local heading=surface.headings[1]
  equal(button.stormSection,heading)
  equal(heading.count.text,1)
  local _,_,_,trayX,trayY=surface.tray:GetPoint()
  local _,_,_,x,y=heading:GetPoint()
  equal(x*heading:GetScale(),trayX+5)
  equal(y*heading:GetScale(),trayY-6-18)
  assert(button:IsShown()and button:IsMouseEnabled()and button:GetAlpha()>0)
 end
 local originalReads=GetContainerItemLink
 local originalMetadata=GetItemInfo
 local reads,metadata=0,0
 function GetContainerItemLink(...)reads=reads+1;return originalReads(...)end
 function GetItemInfo(...)metadata=metadata+1;return originalMetadata(...)end
 local repositioned=0
 local function countMoves(self,...)
  repositioned=repositioned+1
  return Widget.SetPoint(self,...)
 end
 herbs.SetPoint,bankHerbs.SetPoint=countMoves,countMoves
 box:SetText('21')
 local matchedReads=reads
 refresh()
 assert(repositioned==0,'filtered slots in both grids skip placement')
 assert(reads==matchedReads and metadata==0 and edits==1,'layout reused search hits without firing search or reading metadata')
 only(pack,cloth,'Cloth');only(f,bankCloth,'Cloth');stationary()
 assert(herbs:GetAlpha()==0 and not herbs:IsMouseEnabled())
 local oldMenu=menu
 bankCloth.stormSection.header:Run('OnClick','LeftButton')
 bankCloth.stormSection.header:Run('OnClick','RightButton')
 assert(menu==oldMenu and settings.bankSections.folded)
 box:SetText(' 21 ')
 assert(not driver.scripts.OnUpdate,'unchanged membership must not request layout')
 box:SetText('22');refresh()
 assert(repositioned>=2,'returning search matches must be placed again')
 herbs.SetPoint,bankHerbs.SetPoint=nil,nil
 only(pack,herbs,'Herbs');only(f,bankHerbs,'Herbs')
 assert(cloth:GetAlpha()==0 and cloth:GetParent()==clothParent and cloth:GetID()==1)
 assert(cloth:GetScript('OnClick')==cloth.nativeClick and bankHerbs:GetScript('OnClick')==bankHerbs.nativeClick)
 box:SetText('6948');refresh()
 only(f,base,'Travel')
 assert(settings.bankSections.folded and pack.emptySearch:IsShown()and not next(categoryNames(pack)))
 box:SetText('62');refresh()
 only(pack,secondKey,'Keys')
 assert(f.emptySearch:IsShown()and not next(categoryNames(f)))
 box:SetText('61');refresh()
 only(pack,firstKey,'Keys')
 box:SetText('#free');refresh()
 assert(categoryNames(pack)['New / free']and categoryNames(f)['New / free'])
 box:SetText('no matches');refresh()
 assert(pack.emptySearch:IsShown()and f.emptySearch:IsShown())
 assert(not next(categoryNames(pack))and not next(categoryNames(f)));stationary()
 box:Run('OnEscapePressed');refresh()
 stationary()
 for i=4,#tracked do samePoint(tracked[i],points[i])end
 assert(not base:IsShown()and not firstKey:IsShown()and not secondKey:IsShown())
 assert(cloth:GetAlpha()==1 and cloth:IsMouseEnabled()and herbs:GetAlpha()==1 and herbs:IsMouseEnabled())
 assert(not pack.emptySearch:IsShown()and not f.emptySearch:IsShown())
 local free=bagButton(0,3)
 headerClick(cloth);headerClick(herbs);headerClick(free)
 local collapsedTray={absoluteRect(pack.tray)}
 box:SetText('item:');refresh()
 assert(cloth:IsShown()and cloth:GetEffectiveScale()<pack:GetEffectiveScale())
 for _,button in ipairs({cloth,herbs,firstKey,secondKey})do
  local l,b,r,t=absoluteRect(button)
  assert(l>=collapsedTray[1]and b>=collapsedTray[2]and r<=collapsedTray[3]and t<=collapsedTray[4])
 end
 box:SetText('');refresh()
 assert(not cloth:IsShown()and not herbs:IsShown())
 headerClick(cloth,'Expand all')
 box:SetText('21');refresh()
 items[0][1]=nil
 fire('BAG_UPDATE',0);Q.driver:Run('OnEvent','BAG_UPDATE',0)
 now=now+.2;Q.driver:Run('OnUpdate',.2);refresh()
 assert(pack.emptySearch:IsShown()and not next(categoryNames(pack)))
 box:SetText('');refresh()
 samePoint(cloth,points[4]);samePoint(herbs,points[5])
 GetContainerItemLink,GetItemInfo=originalReads,originalMetadata
 items[0][2],items[-2][2]=nil,nil
 pack.keychain:Run('OnClick');refresh()
 pack.categories:Run('OnClick','RightButton');menu['Regroup now']();refresh()
end
headerClick(base,'Expand')
assert(base:IsShown()and not base.stormSection.collapsed)
headerClick(base,'Move later')
assert(base.stormSection==f.headings[2])
headerClick(base,'Pin first')
assert(base.stormSection==f.headings[1])
headerClick(base,'Reset category layout')
assert(not next(settings.bankSections)and base.stormSection==f.headings[1])
headerClick(BankFrameItem2,'Separate gear sets')
assert(categoryNames(f).Sets)
headerClick(BankFrameItem2,'Separate gear sets')
assert(categoryNames(f).Raid)
do
 sizes[0]=6
 items[0][1],items[0][2]=40,41
 fire('BAG_UPDATE',0);refresh()
 local sold,kept,first,second,loot,otherLoot=bagButton(0,1),bagButton(0,2),bagButton(0,3),
  bagButton(0,4),bagButton(0,5),bagButton(0,6)
 local soldPoint,keptPoint=coordinates(sold),coordinates(kept)
 local firstPoint,secondPoint=coordinates(first),coordinates(second)
 local lootPoint,otherLootPoint=coordinates(loot),coordinates(otherLoot)
 local free,other=first.stormSection,sold.stormSection
 assert(firstPoint[4]<secondPoint[4]and firstPoint[5]==secondPoint[5])
 equal(free.count.text,4)

 items[0][5],items[0][6]=42,43
 fire('BAG_UPDATE',0);fire('BAG_UPDATE',0)
 samePoint(loot,lootPoint);samePoint(otherLoot,otherLootPoint)
 assert(driver.scripts.OnUpdate,'arrivals must queue a layout')
 driver:Run('OnUpdate',.1)
 assert(not driver.scripts.OnUpdate,'arrivals share one layout pass')
 samePoint(loot,firstPoint);samePoint(otherLoot,secondPoint)
 samePoint(first,lootPoint);samePoint(second,otherLootPoint)
 equal(free.count.text,2)

 items[0][1],items[0][5]=nil,nil
 fire('BAG_UPDATE',0)
 assert(not driver.scripts.OnUpdate,'selling and consuming only update counts')
 samePoint(sold,soldPoint);samePoint(kept,keptPoint)
 samePoint(loot,firstPoint);samePoint(otherLoot,secondPoint)
 equal(other.count.text,1);equal(free.count.text,3)
 headerClick(kept);headerClick(kept,'Expand')
 samePoint(sold,soldPoint);samePoint(loot,firstPoint)

 items[0][1]=44
 fire('BAG_UPDATE',0);refresh()
 samePoint(sold,firstPoint);samePoint(loot,soldPoint)
 samePoint(kept,keptPoint);samePoint(otherLoot,secondPoint)
 assert(sold.stormSection==free and loot.stormSection==other)
 equal(other.count.text,1);equal(free.count.text,2)
 assert(sold:GetParent()==backpack and sold:GetID()==1 and sold:GetScript('OnClick')==sold.nativeClick)
 assert(GetContainerItemLink(0,1)=='item:44'and not GetContainerItemLink(0,5))
 sold:Run('OnClick','RightButton');equal(sold.nativeClicks,1)
 headerClick(kept);headerClick(kept,'Expand')
 samePoint(sold,firstPoint);samePoint(loot,soldPoint)
 equal(other.count.text,1);equal(free.count.text,2)

 items[0][3],items[0][4]=45,46
 fire('BAG_UPDATE',0);refresh()
 equal(free.count.text,0)
 items[0][2]=nil;fire('BAG_UPDATE',0)
 items[0][2]=47;fire('BAG_UPDATE',0);refresh()
 samePoint(kept,keptPoint)
 equal(other.count.text,1);equal(free.count.text,0)

 sizes[0]=3;wipe(items[0])
 fire('BAG_UPDATE',0);refresh()
end
do
 local first,second,third=BankFrameItem4,bagButton(5,3),bagButton(7,2)
 local firstPoint,secondPoint,thirdPoint=coordinates(first),coordinates(second),coordinates(third)
 local thirdParent=third:GetParent()
 local free=first.stormSection
 items[7][2]=40
 fire('BAG_UPDATE',7);refresh()
 samePoint(third,firstPoint);samePoint(first,thirdPoint)
 equal(free.count.text,2)
 items[-1][4]=41
 fire('PLAYERBANKSLOTS_CHANGED',4);refresh()
 samePoint(first,secondPoint);samePoint(second,thirdPoint);samePoint(third,firstPoint)
 equal(free.count.text,1)
 assert(third:GetParent()==thirdParent and thirdParent:GetID()==7 and third:GetID()==2)
 assert(first:GetParent()==BankFrame and first:GetID()==4 and first:GetScript('OnClick')==first.nativeClick)
 assert(GetContainerItemLink(7,2)=='item:40'and GetContainerItemLink(-1,4)=='item:41')
 headerClick(base,'Regroup this category')
 samePoint(first,secondPoint);samePoint(third,firstPoint)
 items[7][2],items[-1][4]=nil,nil
 fire('BAG_UPDATE',7);fire('PLAYERBANKSLOTS_CHANGED',4);refresh()
 samePoint(third,firstPoint);samePoint(first,secondPoint)
 equal(free.count.text,3)
 f.categories:Run('OnClick','RightButton');menu['Regroup now']();refresh()
end
local material=BankFrameItem3
local materialPoint,freePoint=coordinates(material),coordinates(BankFrameItem4)
local freeHeading=BankFrameItem4.stormSection
local freeTotal=freeHeading.count.text
local edge,relative,relativeEdge=freeHeading.count:GetPoint()
assert(edge=='RIGHT'and relative==freeHeading.label and relativeEdge=='RIGHT','category counts align to the label center')
items[-1][3],items[-1][4]=nil,21
fire('PLAYERBANKSLOTS_CHANGED',3);fire('PLAYERBANKSLOTS_CHANGED',4)
fire('BAG_UPDATE',5);fire('GET_ITEM_INFO_RECEIVED',21);fire('DISPLAY_SIZE_CHANGED');refresh()
samePoint(material,materialPoint);samePoint(BankFrameItem4,freePoint)
assert(freeHeading.count.text==freeTotal-1,'a moved item updates the heading without reflow')
assert(GetContainerItemLink(-1,3)==nil and GetContainerItemLink(-1,4)=='item:21')
headerClick(base)
assert(BankFrameItem4.stormSection.count.text==freeTotal-1)
headerClick(base,'Expand all')
samePoint(BankFrameItem4,freePoint)
headerClick(material,'Regroup this category')
samePoint(BankFrameItem4,materialPoint)
items[-1][3],items[-1][4]=21,nil
headerClick(BankFrameItem4,'Regroup this category')
samePoint(BankFrameItem4,freePoint)
items[-1][3],items[-1][4]=nil,21
f.categories:Run('OnClick','RightButton')
StackSplitFrame:Show();menu['Regroup now']();refresh()
samePoint(BankFrameItem4,freePoint)
StackSplitFrame:Hide();refresh()
samePoint(BankFrameItem4,materialPoint)

cursor='item';sizes[7]=4;fire('BAG_UPDATE',7);refresh()
equal(containers[IsBagOpen(7)].size,2)
cursor=nil;fire('CURSOR_UPDATE');refresh()
equal(containers[IsBagOpen(7)].size,4)
equal(select(2,bagButton(7,4):GetPoint()),f)
sizes[7]=0;fire('PLAYERBANKBAGSLOTS_CHANGED');refresh()
assert(not IsBagOpen(7)and f:IsShown())

settings.splitSets=false;settings.splitMaterials=false;settings.hearthstoneFirst=false
B.ApplySettings();refresh()
headings=categoryNames(f)
assert(headings.Sets and headings.Professions and not headings.Travel and not headings.Raid and not headings.Cloth)
settings.categories=false
B.ApplySettings();refresh()
assert(not next(categoryNames(f)))
CloseBag(5);refresh()
equal(select(2,bagButton(5,1):GetPoint()),f,'bank bag slot toggle keeps its contents in the unified bank')
B.Unified.Close();refresh()
assert(f:IsShown()and not B.Unified.frame:IsShown())
local outline=B.Unified.ArrangeOutline()
assert(outline:IsShown() and outline:GetWidth()>0 and outline:GetHeight()>0 and outline.columns>0)
assert(not B.Unified.frame:IsShown() and not B.Unified.open and f:IsShown())
outline:Hide()
samePoint(money,moneyPoint);equal(money:GetScale(),1);equal(money:GetParent(),backpack)

sizes[7]=2;fire('BAG_UPDATE',7);refresh()
assert(IsBagOpen(7))
settings.enabled=false;B.ApplySettings();refresh()
assert(BankFrame:IsShown()and not f:IsShown()and IsBagOpen(5)and not IsBagOpen(7))
assert(BankFrame:IsMouseEnabled()and bankBackground:GetAlpha()==.67 and BankFramePurchaseButton:IsMouseEnabled())
assert(purchase:GetAlpha()==1 and equipment:GetAlpha()==1 and BankFrameBag7:IsMouseEnabled())
assert(select(2,BankFrameMoneyFrame:GetPoint())==BankFrame)
extra,native=bagButton(5,1)
samePoint(base,basePoint)
equal(base:GetFrameLevel(),1);equal(base:GetFrameStrata(),'MEDIUM');equal(base:GetScale(),1)
if extraPoint[2]==native then samePoint(extra,extraPoint)else equal(select(2,extra:GetPoint()),native)end
assert(native:IsMouseEnabled()and _G[native.name..'CloseButton']:IsMouseEnabled())
samePoint(purchase,purchasePoint);samePoint(equipment,equipmentPoint)

settings.enabled=true;B.ApplySettings();refresh()
assert(f:IsShown()and IsBagOpen(7))
f.close:Run('OnClick');CloseBag(5);CloseBag(7);fire('BANKFRAME_CLOSED');refresh()
assert(not BankFrame:IsShown()and bankBackground:GetAlpha()==.67)
assert(not f:IsShown()and not IsBagOpen(5)and not IsBagOpen(7))
samePoint(base,basePoint)
BankFrame:Show();fire('BANKFRAME_OPENED');refresh()
assert(f:IsShown()and IsBagOpen(5)and IsBagOpen(7))
local reopenedLeft,_,_,reopenedTop=absoluteRect(f)
assert(math.abs(reopenedLeft-78)<.001 and math.abs(reopenedTop-716)<.001,'bank drag persists across bank visits')
do
 local savedTip,savedFree=GameTooltip,GetContainerNumFreeSlots
 GameTooltip={Hide=noop}
 function GetContainerNumFreeSlots(id)if id==5 then return 1,0 end;return savedFree(id)end
 function GetCursorPosition()return 100,100 end
 function MouseIsOver(icon)return icon==f.bagIcons[7]end
 f.bagIcons[5]:Run('OnDragStart');f.bagIcons[5]:Run('OnDragStop');refresh()
 assert(settings.bankBagOrder[3]==5 and not settings.bagOrder)
 assert(select(4,f.bagIcons[5]:GetPoint())>select(4,f.bagIcons[7]:GetPoint()))
 assert(select(4,bagButton(5,1):GetPoint())>select(4,bagButton(7,1):GetPoint()))
 GameTooltip,GetContainerNumFreeSlots=savedTip,savedFree
end
-- An open bank can manage a replacement even if the backpack is closed.
do
 local oldItem=GetItemInfo
 function GetItemInfo(link)
  if link=='item:80'then return 'Spare',link,1,1,1,'Container','',1,'INVTYPE_BAG','bag',1 end
  return oldItem(link)
 end
 local picked,placed
 function GetCursorInfo()if picked then return 'item',80,'item:80'end end
 function PickupContainerItem(bag,slot)assert(bag==0 and slot==1);picked=true end
 function PickupInventoryItem(id)assert(picked and id==68);placed=id;picked=nil end
 items[0][1]=80
 f.bagIcons[5]:Run('OnClick','RightButton')
 assert(menu.Spare and menu['Remove bag'])
 items[0][1]=nil;menu.Spare();assert(not placed,'stale replacement is rejected')
 items[0][1]=80;menu.Spare();assert(placed==68 and not picked)
 local action=menu.Spare
 placed=nil;BankFrame:Hide();action();assert(not placed and not picked,'a closed bank rejects a stale menu')
end
print('PASS: One Bag and bank compact search, native clicks, Ctrl-only assignments, footer alignment, bank controls, arrivals, category gaps, resizing and restoration')
