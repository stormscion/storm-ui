local function noop()end
local function unexpected()error('One Bag must only move the display')end
local function equal(actual,expected,message)
 assert(actual==expected,(message or 'unexpected value')..': '..tostring(actual)..' ~= '..tostring(expected))
end
local Widget={}
Widget.__index=Widget
local driver
function CreateFrame(_,name,parent)
 local frame=setmetatable({name=name,parent=parent,shown=true,scale=1,level=1,strata='MEDIUM',
  points={},scripts={},hooks={},events={},alpha=1,width=36,height=36,mouse=true},Widget)
 if name then _G[name]=frame end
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
function Widget:SetScript(name,fn)self.scripts[name]=fn end
function Widget:HookScript(name,fn)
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
function Widget:SetTextColor(...)self.color={...}end
for _,name in ipairs({'SetAllPoints','SetJustifyH','SetClampedToScreen',
 'SetMovable','SetDontSavePosition','RegisterForDrag','RegisterForClicks','SetHighlightTexture',
 'Enable','Disable','SetWordWrap','SetBackdrop','SetBackdropBorderColor'})do Widget[name]=noop end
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
 button:SetScript('OnClick',function(self)return self end)
 return button
end
for i=1,NUM_BANKGENERIC_SLOTS do nativeSlot(BankFrame,'BankFrameItem'..i,i)end
local purchase=nativeSlot(BankFrame,'BankFramePurchaseInfo',1)
local equipment=nativeSlot(BankFrame,'BankFrameBag1',5)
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
function InCombatLockdown()return false end
function GetScreenWidth()return UIParent.width end
function GetScreenHeight()return UIParent.height end
function GetInventorySlotInfo()return 1,'empty' end
function GetInventoryItemLink()end
function ContainerIDToInventoryID(id)return 19+id end
SetPortraitToTexture,SetBagPortraitTexture=noop,noop
local cursor
function GetCursorInfo()return cursor end
PickupContainerItem,UseContainerItem,SplitContainerItem=unexpected,unexpected,unexpected
local menu
function UIDropDownMenu_CreateInfo()return {}end
function UIDropDownMenu_AddButton(info)menu[info.text]=info.func end
function UIDropDownMenu_Initialize(frame,fn)frame.initialize=fn end
function ToggleDropDownMenu(_,_,frame)menu={};frame.initialize(frame,1)end

local settings={enabled=false,columns=8}
local cfg={unified=settings}
EpochModsStormscion={
 Settings=function()return cfg end,ModuleEnabled=function()return true end,
 CreateToolbarButton=function(parent)return CreateFrame('Button',nil,parent)end,
 CPA={schemas={bags={sections={}}},SetBagPanelAppearance=noop,SetBagInsetAppearance=noop,
  SetBagBackgroundOpacity=noop,Font=function(label,size)label.fontSize=size end},
 GearRack={BagSetIndex=function()return {[11]='Raid',[12]='PvP'},function(link)return tonumber(link:match('%d+'))end end},
 Bags={ApplySettings=noop,BackgroundOpacity=function()return 100 end,RefreshItemClasses=noop,
  Classify=function(_,class)return class end,Subgroup=noop,ItemLess=function(a,b)return a.id<b.id end,
  UnifiedBagOrder=function()return {0}end,Organize=unexpected,OrganizeBank=unexpected,
  IsOrganizing=function()return false end},
}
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
 assert(disjoint(f,BankFrame)and disjoint(f,pack),'bank and carried grids should fit together beside the native bank')
 return (center-bottom)/pack:GetEffectiveScale()
end
local footerCenter=checkFooter()
settings.scale=75;B.ApplySettings();refresh()
equal(pack:GetScale(),.75)
checkFooter()
BackpackTokenFrame:Show();fire('DISPLAY_SIZE_CHANGED');refresh()
assert(math.abs(checkFooter()-footerCenter)<.001,'watched tokens keep the readout row in place')
BackpackTokenFrame:Hide()
settings.scale=nil;B.ApplySettings();refresh()
samePoint(purchase,purchasePoint);samePoint(equipment,equipmentPoint)
assert(purchase:IsShown()and equipment:IsShown()and purchase:IsMouseEnabled()and equipment:IsMouseEnabled())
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
local box=CreateFrame('EditBox',nil,UIParent)
B.QoL={searchBox=box}
box:SetScript('OnTextChanged',function()
 if box:GetText()==''then B.Unified.UpdateSearchResults()else B.Unified.UpdateSearchResults(0,1)end
end)
box:SetText('hearth');B.ApplySettings();refresh()
assert(base:IsShown()and settings.bankSections.folded,'search should reveal folded matches')
box:SetText('');box:Run('OnTextChanged');refresh()
assert(not base:IsShown(),'clearing search restores folded state')
B.QoL=nil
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
extra,native=bagButton(5,1)
samePoint(base,basePoint)
equal(base:GetFrameLevel(),1);equal(base:GetFrameStrata(),'MEDIUM');equal(base:GetScale(),1)
if extraPoint[2]==native then samePoint(extra,extraPoint)else equal(select(2,extra:GetPoint()),native)end
assert(native:IsMouseEnabled()and _G[native.name..'CloseButton']:IsMouseEnabled())
samePoint(purchase,purchasePoint);samePoint(equipment,equipmentPoint)

settings.enabled=true;B.ApplySettings();refresh()
assert(f:IsShown()and IsBagOpen(7))
BankFrame:Hide();CloseBag(5);CloseBag(7);fire('BANKFRAME_CLOSED');refresh()
assert(not f:IsShown()and not IsBagOpen(5)and not IsBagOpen(7))
samePoint(base,basePoint)
BankFrame:Show();fire('BANKFRAME_OPENED');refresh()
assert(f:IsShown()and IsBagOpen(5)and IsBagOpen(7))
print('PASS: One Bag footer alignment, unified bank controls, category gaps, resizing, and native restoration')
