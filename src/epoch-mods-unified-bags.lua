-- Present the client's existing carried slots in one window. Each button
-- keeps its native parent, ID, scripts, stock updates and interaction rules.
do
local E=EpochModsStormscion
local B,C=E.Bags,E.CPA
if not B or not C then return end
local U={bags={},sizes={},free={},families={},closed={},equipped={}}
B.Unified=U
local panel,enabled,refresh,hooked
local dragBag,nativeBagDrag,dragGhost
local held={}
local specialtyMarks={}
local watched={}
local driver=CreateFrame('Frame')
U.driver=driver
local LAST=NUM_BAG_SLOTS or 4
local PITCH,GRID_TOP=40,91
local MIN_SCALE,MAX_SCALE=50,150
local EMPTY_SLOT=[[Interface\Buttons\UI-EmptySlot]]
local familyColors={
 [1]={.83,.67,.41},[2]={.83,.67,.41}, -- arrows and ammunition
 [4]={.72,.46,.9},[8]={.85,.61,.36},[16]={.5,.72,.92},
 [32]={.51,.82,.36},[64]={.75,.47,.94},[128]={.94,.63,.31},
 [512]={.43,.76,.96},[1024]={.52,.72,.82},
}
local specialtyColor={.36,.74,.68}
local specialtyBackdrop={edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=6}
local art={'Portrait','BackgroundTop','BackgroundMiddle1','BackgroundMiddle2','BackgroundBottom','Background1Slot','Name','CloseButton','PortraitButton'}
local events={'BAG_UPDATE','UNIT_INVENTORY_CHANGED','DISPLAY_SIZE_CHANGED','PLAYER_ENTERING_WORLD','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','CURSOR_UPDATE'}
if E.Profiles then E.Profiles.RegisterDefaults('bags',{backgroundOpacity=100,unified={enabled=false,columns=3,scale=100,categories=false,splitSets=false,splitMaterials=false}})end
function U.Categorized()
 local s=E.Settings('bags').unified
 return s and s.enabled and s.categories
end
local function carried(id)return type(id)=='number'and id>=0 and id<=LAST end
local function cursorFree()return not GetCursorInfo or not GetCursorInfo()end
local function hasSplit()
 return StackSplitFrame and StackSplitFrame:IsShown()
end
local function positionState(widget)
 local state={scale=widget:GetScale(),points={}}
 for i=1,widget:GetNumPoints()do state.points[i]={widget:GetPoint(i)}end
 return state
end
local function restorePosition(widget,state)
 if not state then return end
 if state.parent and widget:GetParent()~=state.parent then widget:SetParent(state.parent)end
 widget:SetScale(state.scale);widget:ClearAllPoints()
 for _,point in ipairs(state.points)do widget:SetPoint(unpack(point,1,5))end
end
local function placeWidget(widget,left,relative,right,x,y)
 local parent=widget:GetParent()
 local scale=panel:GetEffectiveScale()/parent:GetEffectiveScale()
 widget:SetScale(scale);widget:ClearAllPoints();widget:SetPoint(left,relative,right,x,y)
end
local function mask(record,widget)
 if not widget or record.hidden[widget]then return end
 record.hidden[widget]={alpha=widget:GetAlpha(),mouse=widget.IsMouseEnabled and widget:IsMouseEnabled()}
 widget:SetAlpha(0)
 if widget.EnableMouse then widget:EnableMouse(false)end
end
function U.NativeBackgroundMask(frame,texture)
 local record=held[frame]
 return record and record.hidden[texture]
end
function U.ApplyBackgroundOpacity(opacity)
 if not panel then return end
 C.SetBagBackgroundOpacity(panel,opacity)
 C.SetBagBackgroundOpacity(panel.tray,opacity)
end
local function releaseSlotFace(state)
 local face=state.face
 if not face then return end
 if state.faceMode=='hidden'then
  if face:GetAlpha()==0 then face:SetAlpha(state.faceAlpha)end
 elseif face:GetTexture()==EMPTY_SLOT then
  face:SetTexture(state.faceTexture);face:SetSize(state.faceWidth,state.faceHeight)
  if state.faceUV then face:SetTexCoord(unpack(state.faceUV))end
 end
 state.face,state.faceMode,state.faceTexture,state.faceUV,state.faceAlpha=nil,nil,nil,nil,nil
end
local function styleSlotFace(button,state,family)
 local mode
 if button.hasItem then mode=family>0 and'hidden'
 else mode=family>0 and'well'or'empty'end
 local face=button:GetNormalTexture()
 if face and state.face==face and state.faceMode==mode then
  if mode=='hidden'and face:GetAlpha()==0 or mode~='hidden'and face:GetTexture()==EMPTY_SLOT then return end
 end
 releaseSlotFace(state)
 if not face or not mode or mode=='empty'and face:GetTexture()==EMPTY_SLOT then return end
 state.face,state.faceMode=face,mode
 if mode=='hidden'then
  state.faceAlpha=face:GetAlpha();face:SetAlpha(0)
  return
 end
 state.faceTexture=face:GetTexture()
 state.faceWidth,state.faceHeight=face:GetWidth(),face:GetHeight()
 if mode=='well'and face.GetTexCoord then state.faceUV={face:GetTexCoord()}end
 face:SetTexture(EMPTY_SLOT)
 if mode=='well'then
  -- The profession outline replaces the baked bronze edge. Keep the well art.
  face:SetTexCoord(14/64,49/64,14/64,49/64)
  face:SetSize(state.faceWidth*35/64,state.faceHeight*35/64)
 else
  -- Keep the general empty slot at the original visible size.
  face:SetSize(state.faceWidth*39/45,state.faceHeight*39/45)
 end
end
local function makeSpecialtyBorder(parent)
 local border=CreateFrame('Frame',nil,parent)
 border:EnableMouse(false);border:SetBackdrop(specialtyBackdrop)
 return border
end
local function colorSpecialtyBorder(border,family)
 local color=familyColors[family]or specialtyColor
 if border.specialtyFamily~=family then
  border:SetBackdropBorderColor(color[1],color[2],color[3],1)
  border.specialtyFamily=family
 end
 border:Show()
end
local function markSpecialty(button,index,family)
 local mark=specialtyMarks[index]
 if not mark then
  mark=makeSpecialtyBorder(panel)
  mark:SetFrameLevel(panel:GetFrameLevel()+6);specialtyMarks[index]=mark
 end
 mark.slot=button
 mark:ClearAllPoints()
 mark:SetPoint('TOPLEFT',button,'TOPLEFT',-1,1);mark:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',1,-1)
 colorSpecialtyBorder(mark,family)
end
local function styleBagIcon(button,family)
 local border=button.specialtyBorder
 if family>0 then
  if not border then
   border=makeSpecialtyBorder(button);border:SetAllPoints(button);button.specialtyBorder=border
  end
  button:GetNormalTexture():SetAlpha(0)
  colorSpecialtyBorder(border,family)
 elseif border then
  button:GetNormalTexture():SetAlpha(1);border:Hide()
 end
end
local function releaseFrame(frame)
 local record=held[frame]
 if not record then return end
 held[frame]=nil
 for button,state in pairs(record.slots)do
  if state.bagGlow then state.bagGlow:Hide()end
  releaseSlotFace(state);restorePosition(button,state)
 end
 for part,state in pairs(record.hidden)do
  if part:GetAlpha()==0 then part:SetAlpha(state.alpha)end
  if part.EnableMouse and state.mouse~=nil then part:EnableMouse(state.mouse==true or state.mouse==1)end
 end
 if record.mouse~=nil then frame:EnableMouse(record.mouse==true or record.mouse==1)end
 if record.strata then frame:SetFrameStrata(record.strata);frame:SetFrameLevel(record.level)end
end
local search,searchState,coin,coinState,token,tokenState
local function releaseHeader()
 if search then restorePosition(search,searchState);search=nil;searchState=nil end
 if coin then restorePosition(coin,coinState);coin=nil;coinState=nil end
 if token then restorePosition(token,tokenState);token=nil;tokenState=nil end
end
local function clearBagDrag()
 dragBag,nativeBagDrag=nil,nil
 if dragGhost then dragGhost:Hide();dragGhost:SetScript('OnUpdate',nil)end
end
local function stop()
 U.hoverBag=nil
 clearBagDrag()
 releaseHeader()
 for frame in pairs(held)do releaseFrame(frame)end
 if panel then panel:Hide()end
 U.open=false
 wipe(U.bags);wipe(U.sizes);wipe(U.free);wipe(U.closed);wipe(U.equipped)
end
local function request()
 if enabled and not U.syncing and not U.closing then driver:SetScript('OnUpdate',refresh)end
end
function U.RefreshCategories()
 if U.open and U.Categorized()then request()end
end
local function nativeFrame(id)
 local index=IsBagOpen(id)
 return type(index)=='number'and _G['ContainerFrame'..index]or nil
end
local function frameHidden(frame)
 local id=frame:GetID()
 if coin and coin:GetParent()==frame then restorePosition(coin,coinState);coin=nil;coinState=nil end
 if token and token:GetParent()==frame then restorePosition(token,tokenState);token=nil;tokenState=nil end
 releaseFrame(frame)
 if carried(id)and enabled and not U.closing and not U.syncing then
  U.closed[id]=true;request()
 end
end
local function observe(frame)
 if not frame or watched[frame] then return end
 watched[frame]=true
 frame:HookScript('OnHide',frameHidden)
end
function U.Close()
 if not U.open then return end
 U.closing=true;stop()
 for id=0,LAST do if nativeFrame(id)then CloseBag(id)end end
 U.closing=false
end
local function tip(button,title,detail)
 GameTooltip:SetOwner(button,'ANCHOR_LEFT');GameTooltip:SetText(title)
 if detail then GameTooltip:AddLine(detail,1,1,1,true)end
 GameTooltip:Show()
end
local function iconButton(parent,icon,interactive)
 local b=CreateFrame('Button',nil,parent);b:SetSize(24,24)
 b:SetNormalTexture([[Interface\Buttons\UI-Quickslot2]])
 local rim=b:GetNormalTexture()
 rim:ClearAllPoints();rim:SetAllPoints(b);rim:SetTexCoord(12/64,51/64,12/64,51/64)
 if interactive then b:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]],'ADD')end
 local t=b:CreateTexture(nil,'ARTWORK');t:SetPoint('TOPLEFT',b,'TOPLEFT',3,-3);t:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-3,3)
 t:SetTexCoord(.08,.92,.08,.92);t:SetTexture(icon);b.art=t
 b:SetScript('OnLeave',function()GameTooltip:Hide()end)
 return b
end
local function canMoveBag()
 return not InCombatLockdown() and not hasSplit() and not B.IsOrganizing()
end
local function moveDisplayedBag(source,target)
 if source==target then return end
 local settings=E.Settings('bags').unified
 local order=B.UnifiedBagOrder(settings)
 local from,to
 for i=2,#order do
  if order[i]==source then from=i end
  if order[i]==target then to=i end
 end
 if not(from and to)then return end
 table.remove(order,from);table.insert(order,to,source)
 table.remove(order,1);settings.bagOrder=order
 request()
end
local function updateDragGhost(self)
 local x,y=GetCursorPosition()
 local scale=self:GetEffectiveScale()
 self:SetPoint('CENTER',UIParent,'BOTTOMLEFT',x/scale+10,y/scale-10)
end
local function startBagDrag(button)
 if not canMoveBag()or not cursorFree()then return end
 local bag=button.bag
 local size=GetContainerNumSlots(bag)
 if size<=0 then return end
 GameTooltip:Hide();clearBagDrag()
 -- Empty bags can still use the native item cursor when dropped into a
 -- regular inventory slot. Filled bags can move in the display.
 if GetContainerNumFreeSlots(bag)==size then
  PickupBagFromSlot(button:GetID())
  if not cursorFree()then dragBag,nativeBagDrag=bag,true;request();return end
 end
 dragBag=bag
 if not dragGhost then
  dragGhost=iconButton(UIParent,button.art:GetTexture(),false)
  dragGhost:SetFrameStrata('TOOLTIP');dragGhost:EnableMouse(false);dragGhost:SetAlpha(.8)
 end
 dragGhost.art:SetTexture(button.art:GetTexture())
 dragGhost:SetScale(panel:GetEffectiveScale()/UIParent:GetEffectiveScale())
 updateDragGhost(dragGhost);dragGhost:SetScript('OnUpdate',updateDragGhost);dragGhost:Show()
end
local function stopBagDrag(button)
 if nativeBagDrag or dragBag~=button.bag then return end
 local source=dragBag
 clearBagDrag()
 if not canMoveBag()or not cursorFree()then return end
 for id=1,LAST do
  if MouseIsOver(panel.bagIcons[id])then moveDisplayedBag(source,id);return end
 end
end
local function equipBag(button)
 if not canMoveBag() then return end
 local kind,id,link=GetCursorInfo()
 if kind~='item' then return end
 local source=dragBag
 if nativeBagDrag and source and button.bag~=source then
  ClearCursor();clearBagDrag()
  if cursorFree()then moveDisplayedBag(source,button.bag)end
  return
 end
 local _,_,_,_,_,_,_,_,slot=GetItemInfo(link or id)
 if slot~='INVTYPE_BAG' and slot~='INVTYPE_QUIVER' then return end
 local bag=button.bag
 local size=GetContainerNumSlots(bag)
 if size>0 and GetContainerNumFreeSlots(bag)~=size then return end
 PutItemInBag(button:GetID())
 request()
end
local function equippedBag(bag)
 return GetInventoryItemLink('player',ContainerIDToInventoryID(bag)) or false
end
local function updateBagIcon(button,bag)
 if bag==0 then SetBagPortraitTexture(button.art,bag);return end
 local item=equippedBag(bag)
 if item==U.equipped[bag]then return end
 U.equipped[bag]=item
 if item then SetBagPortraitTexture(button.art,bag)
 else button.art:SetTexture(button.emptyArt)end
end
local function stopMoving(self)
 if not self.movingBag then return end
 self:StopMovingOrSizing();self.movingBag=nil
 local right,bottom=self:GetRight(),self:GetBottom()
 if right and bottom then
  local ratio=self:GetEffectiveScale()/UIParent:GetEffectiveScale()
  local settings=E.Settings('bags').unified
  if settings then settings.position={x=right*ratio-UIParent:GetRight(),y=bottom*ratio-UIParent:GetBottom()}end
 end
 if self:IsShown()then request()end
end
local function toggleCategory(key)
 local settings=E.Settings('bags').unified
 settings[key]=not settings[key]
 if key=='categories'and settings.categories then
  if B.AutoSort then B.AutoSort.ManualInput(false)end
  local running,bank=B.IsOrganizing()
  if running and not bank then B.InterruptAutomaticSort()end
 end
 request()
end
local categoryMenu
local function openCategoryMenu(button)
 if not categoryMenu then
  categoryMenu=CreateFrame('Frame','StormBagCategoriesMenu',UIParent,'UIDropDownMenuTemplate')
  UIDropDownMenu_Initialize(categoryMenu,function(_,level)
   local function add(key,label)
    local info=UIDropDownMenu_CreateInfo()
    info.text=label;info.isNotRadio=true;info.checked=E.Settings('bags').unified[key]
    info.func=function()toggleCategory(key)end
    UIDropDownMenu_AddButton(info,level)
   end
   add('categories','Show categories')
   add('splitSets','Separate gear sets')
   add('splitMaterials','Separate material types')
  end,'MENU')
 end
 ToggleDropDownMenu(1,nil,categoryMenu,button,0,0)
end
local function build()
 local f=CreateFrame('Frame','StormUIUnifiedBags',UIParent)
 -- Keep the bag surface above the action-bar editing handles and utility tray.
 f:SetFrameStrata('DIALOG');f:SetFrameLevel(24);f:EnableMouse(true);f:SetClampedToScreen(true)
 f:SetMovable(true);f:SetDontSavePosition(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',function(self)
  if cursorFree()and not hasSplit()then self.movingBag=true;self:StartMoving()end
 end)
 f:SetScript('OnDragStop',stopMoving)
 f:SetScript('OnHide',function(self)
  if B.DestroyItems then B.DestroyItems.Close(self)end
  clearBagDrag();stopMoving(self)
 end)
 C.SetBagPanelAppearance(f,true)
 local tray=CreateFrame('Frame',nil,f);tray:SetFrameLevel(f:GetFrameLevel());tray:EnableMouse(false)
 C.SetBagInsetAppearance(tray,true)
 f.tray=tray
 local emptySearch=tray:CreateFontString(nil,'OVERLAY');C.Font(emptySearch,12,'OUTLINE')
 emptySearch:SetPoint('CENTER',tray,'CENTER')
 emptySearch:SetTextColor(.93,.83,.63);emptySearch:SetText('No matching items');emptySearch:Hide()
 f.emptySearch=emptySearch
 local portrait=f:CreateTexture(nil,'ARTWORK');portrait:SetSize(42,42);portrait:SetPoint('TOPLEFT',f,'TOPLEFT',16,-10)
 SetPortraitToTexture(portrait,[[Interface\Buttons\Button-Backpack-Up]])
 local ring=f:CreateTexture(nil,'OVERLAY');ring:SetSize(58,58);ring:SetPoint('CENTER',portrait,'CENTER',1,-2)
 ring:SetTexture([[Interface\Minimap\MiniMap-TrackingBorder]]);ring:SetTexCoord(0,40/64,0,40/64)
 local title=f:CreateFontString(nil,'OVERLAY');C.Font(title,13,'OUTLINE')
 title:SetPoint('TOPLEFT',portrait,'RIGHT',8,12);title:SetText((GetBagName and GetBagName(0))or'Backpack');title:SetTextColor(1,.82,.15,1)
 title:SetJustifyH('LEFT')
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-5,-5)
 close:SetScript('OnClick',U.Close)
 local categories=E.CreateToolbarButton(f,'categories');categories:SetPoint('RIGHT',close,'LEFT',-2,0)
 categories:RegisterForClicks('LeftButtonUp','RightButtonUp')
 categories:SetScript('OnClick',function(self,button)
  if button=='RightButton'then openCategoryMenu(self)else toggleCategory('categories')end
 end)
 categories:SetScript('OnEnter',function(self)
  tip(self,U.Categorized()and 'Switch to grid' or 'Show categories','Group items without moving them. Right-click for gear set and material options.')
 end)
 f.categories=categories;f.headings={}
 local sort=E.CreateToolbarButton(f,'sort');sort:SetPoint('RIGHT',categories,'LEFT',-2,0)
 sort:RegisterForClicks('LeftButtonUp','RightButtonUp')
 sort:SetScript('OnClick',function(_,button)if button=='RightButton'then B.OpenSettings()else B.Organize(false)end end)
 sort:SetScript('OnEnter',function(self)tip(self,'Organize bags','Left-click to sort the entire carried inventory. Right-click for Bags settings.')end)
 if B.DestroyItems then
  local destroy=E.CreateToolbarButton(f,'junk')
  destroy:SetPoint('RIGHT',sort,'LEFT',-2,0)
  B.DestroyItems.SetButtonActions(destroy,f)
  f.destroy=destroy
 end
 f.title=title
 f.sort=sort;f.bagIcons={}
 for id=0,LAST do
  local bag=id
  local button=iconButton(f,[[Interface\Icons\INV_Misc_Bag_08]],true)
  if bag>0 then
   local inventoryID,emptyArt=GetInventorySlotInfo('Bag'..(bag-1)..'Slot')
   button.bag=bag;button.emptyArt=emptyArt
   button:SetID(ContainerIDToInventoryID(bag) or inventoryID)
   button:RegisterForDrag('LeftButton')
   button:RegisterForClicks('LeftButtonUp','RightButtonUp')
   button:SetScript('OnDragStart',startBagDrag)
   button:SetScript('OnDragStop',stopBagDrag)
   button:SetScript('OnReceiveDrag',equipBag)
   button:SetScript('OnClick',function(self,click)if click=='RightButton'then B.EmptyBag(bag)else equipBag(self)end end)
  end
  button:SetScript('OnEnter',function(self)
   U.HighlightBag(bag)
   local slots=GetContainerNumSlots(bag)or 0
   local name=(GetBagName and GetBagName(bag))or ('Bag '..bag)
   if slots>0 then name=name..(' |cffffff00(%d)|r'):format(slots)end
   local detail
   if bag>0 then
    detail=slots>0 and 'Drag onto another bag icon to reorder. Empty bags can also be dragged to a free inventory slot. Right-click to move this bag’s contents.'or 'Drop a bag from your inventory here to equip it.'
   end
   tip(self,name,detail)
  end)
  button:SetScript('OnLeave',function()U.HighlightBag(nil);GameTooltip:Hide()end)
  f.bagIcons[id]=button
 end
 local count=f:CreateFontString(nil,'OVERLAY');C.Font(count,11,'OUTLINE')
 count:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',14,14);count:SetTextColor(.93,.83,.63)
 f.count=count
 f:Hide();return f
end
function U.HighlightBag(id)
 U.hoverBag=id
 for frame,record in pairs(held)do
  local wanted=frame:GetID()==id
  for button,state in pairs(record.slots)do
   local glow=state.bagGlow or button.stormBagGlow
   if wanted and not glow then
    glow=button:CreateTexture(nil,'ARTWORK');glow:SetTexture([[Interface\Buttons\WHITE8X8]])
    glow:SetPoint('TOPLEFT',button,'TOPLEFT',4,-4);glow:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',-4,4)
    glow:SetVertexColor(.35,.72,1,.36);button.stormBagGlow=glow
   end
   if glow then state.bagGlow=glow;if wanted then glow:Show()else glow:Hide()end end
  end
 end
end
function U.UpdateSearchResults(matches)
 if not panel or not U.open then return end
 if matches==0 then panel.emptySearch:Show()else panel.emptySearch:Hide()end
 for i=1,panel.headingCount or 0 do
  if matches==0 then panel.headings[i]:Hide()else panel.headings[i]:Show()end
 end
 local filtered=B.QoL and B.QoL.IsSearchFiltered
 for _,mark in ipairs(specialtyMarks)do
  if mark:IsShown()then mark:SetAlpha(filtered and filtered(mark.slot)and 0 or 1)end
 end
end
local function totalReadout()
 if not panel or not U.open then return end
 local free,total=0,0
 for id=0,LAST do free=free+(U.free[id]or 0);total=total+(U.sizes[id]or 0)end
 local value=free..' / '..total..' free'
 if U.readout~=value then panel.count:SetText(value);U.readout=value end
end
local function updateBag(id)
 local free,family
 if GetContainerNumFreeSlots then free,family=GetContainerNumFreeSlots(id)end
 U.free[id]=tonumber(free)or 0
 family=tonumber(family)or 0;U.families[id]=family
 return family
end
local function watchedTokens(backpack)
 local watch=BackpackTokenFrame
 if backpack and watch then
  local parent=watch:GetParent()
  if parent==backpack or parent==_G[backpack:GetName()..'MoneyFrame']then return watch end
 end
end
local function connectHeader(backpack)
 local box=B.QoL and B.QoL.searchBox
 if box~=search then
  if search then restorePosition(search,searchState)end
  search=box;searchState=nil
  if box then
   searchState=positionState(box);searchState.parent=box:GetParent()
   box:SetParent(panel)
  end
 end
 if search then placeWidget(search,'TOPRIGHT',panel,'TOPRIGHT',-15,-63)end
 local money=backpack and _G[backpack:GetName()..'MoneyFrame']
 if money~=coin then
  if coin then restorePosition(coin,coinState)end
  coin=money;coinState=money and positionState(money)
 end
 if coin then placeWidget(coin,'BOTTOMRIGHT',panel,'BOTTOMRIGHT',-12,10)end
 local watch=watchedTokens(backpack)
 if watch~=token then
  if token then restorePosition(token,tokenState)end
  token=watch;tokenState=watch and positionState(watch)
 end
 if token then placeWidget(token,'BOTTOMRIGHT',panel,'BOTTOMRIGHT',-13,26)end
 if search and search:IsShown()then
  local onTextChanged=search:GetScript('OnTextChanged')
  if onTextChanged then onTextChanged(search)end
 else U.UpdateSearchResults()end
end
-- Sections reorder the coordinates of native slots only. In particular, a
-- stack shared by two saved outfits must still have exactly one click target.
local sections={quest={'1','Quests'},sets={'2','Sets'},equipment={'3','Equipment'},
 consumables={'4','Consumables'},profession={'5','Professions'},misc={'6','Other'},
 review={'6r','Review'},vendor={'6v','Vendor'},junk={'7','Junk'},empty={'8','Free slots'}}
-- Choose breaks between consecutive sections, keeping their reading order.
-- At most six sections fit across an 18-column bag. Compare only those
-- possibilities, once per heading, independent of the number of items.
function U.PackSections(groups,columns)
 local cost,ends,rows={[#groups+1]=0},{},{}
 for first=#groups,1,-1 do
  local height=1
  for last=first,math.min(#groups,first+math.floor(columns/3)-1)do
   local used
   repeat
    used=0
    for i=first,last do used=used+math.max(3,math.ceil(#groups[i]/height))end
    if used>columns then height=height+1 end
   until used<=columns
   local score=19+height*PITCH+cost[last+1]
   if not cost[first]or score<=cost[first]then
    cost[first],ends[first],rows[first]=score,last,height
   end
  end
 end
 local first,y=1,0
 while first<=#groups do
  local last,height=ends[first],rows[first]
  local left=columns
  for i=first,last do
   local g=groups[i]
   g.span=math.max(3,math.ceil(#g/height));left=left-g.span
  end
  -- Give spare columns to the densest block first.
  while left>0 do
   local best
   for i=first,last do
    local g=groups[i]
    if #g>g.span and (not best or #g*best.span>#best*g.span)then best=g end
   end
   if not best then break end
   best.span=best.span+1;left=left-1
  end
  local x=0
  for i=first,last do
   local group=groups[i]
   group.x,group.y,group.width=x,y,group.span*PITCH-4
   for n,item in ipairs(group)do
    item.x=x+(n-1)%group.span*PITCH
    item.y=y+19+math.floor((n-1)/group.span)*PITCH
   end
   x=x+group.span*PITCH
  end
  y=y+19+height*PITCH;first=last+1
 end
 return y
end
function U.CategoryLayout(settings,columns,order)
 local profile=E.Settings('bags')
 local destroy=B.DestroyItems
 local automatic=destroy and destroy.AutomaticRules()
 B.RefreshItemClasses()
 local sets,itemID
 if E.GearRack and E.GearRack.BagSetIndex then sets,itemID=E.GearRack.BagSetIndex()end
 local groups,byKey,slots={},{},{}
 local function add(item,category,detail)
  local section=sections[category]
  local key=section[1]..(detail or '')
  local group=byKey[key]
  if not group then
   group={key=key,label=detail or section[2]}
   groups[#groups+1]=group;byKey[key]=group
  end
  group[#group+1]=item
 end
 U.waiting=nil
 for _,bag in ipairs(order)do
  for slot=1,U.sizes[bag]or 0 do
   local link=GetContainerItemLink(bag,slot)
   local icon,count=GetContainerItemInfo(bag,slot)
   local item={position=#slots+1,link=link or '',count=count or 1,id=0,category='misc'}
   slots[item.position]=item
   if link then
    local name,_,q,level,req,class,sub,_,loc,_,value=GetItemInfo(link)
    local quest,questID
    if GetContainerItemQuestInfo then quest,questID=GetContainerItemQuestInfo(bag,slot)end
    item.id=tonumber(link:match('item:(%d+)'))or 0
    item.name,item.quality,item.itemLevel,item.requiredLevel=name,q,level,req
    item.subclass,item.equipLoc,item.sellPrice=sub,loc,value
    item.family=GetItemFamily and GetItemFamily(link)
    item.category=B.Classify(item.id,class,quest==true or quest==1 or (tonumber(questID)or 0)>0,profile,loc,q)
    item._subgroup=B.Subgroup(item)
    item._sortName=(name or ''):lower()
    local set=sets and sets[itemID(link)]
    local action=automatic and destroy.AutomaticCategory(automatic,bag,slot,item.id,q)
    if set then add(item,'sets',settings.splitSets and set)
    elseif action and item.category~='quest'then add(item,action)
    elseif item.category=='profession'and settings.splitMaterials and sub and sub~=''then add(item,'profession',sub)
    elseif item.category=='misc'and q==0 and value and value>0 then add(item,'vendor')
    else add(item,item.category)end
    if not name then U.waiting=true end
   elseif icon then add(item,'misc');U.waiting=true
   else add(item,'empty')end
  end
 end
 table.sort(groups,function(a,b)return a.key<b.key end)
 local function less(a,b)return B.ItemLess(a,b,profile)end
 for _,group in ipairs(groups)do
  if group.key~='8'then table.sort(group,less)end
 end
 return slots,groups,U.PackSections(groups,columns)
end
local function layout(total,settings)
 if not panel then
  panel=build();U.frame=panel
  U.ApplyBackgroundOpacity(B.BackgroundOpacity())
 end
 local nearest=math.ceil(math.sqrt(total*(settings.categories and 1.7 or 1)))
 local preferred=math.floor(tonumber(settings.columns)or 3)
 local columns=preferred<=3 and nearest or preferred
 columns=math.max(4,math.min(18,columns))
 local width=math.max(285,columns*PITCH+22)
 local order=B.UnifiedBagOrder(settings)
 local gridHeight=math.ceil(total/columns)*PITCH
 local positions,groups
 if settings.categories then
  positions,groups,gridHeight=U.CategoryLayout(settings,columns,order)
  panel.sort:Hide()
 else panel.sort:Show();U.waiting=nil end
 local nextButton=settings.categories and panel.categories or panel.sort
 if panel.destroy then
  panel.destroy:ClearAllPoints();panel.destroy:SetPoint('RIGHT',nextButton,'LEFT',-2,0)
 end
 panel.title:SetPoint('BOTTOMRIGHT',panel.destroy or nextButton,'LEFT',-5,-15)
 local watch=watchedTokens(U.bags[0])
 local footer=(watch and watch:IsShown())and 55 or 34
 local height=GRID_TOP+gridHeight+footer
 local gridX=(width-columns*PITCH)*.5
 local position=type(settings.position)=='table'and settings.position
 local x,y=position and tonumber(position.x),position and tonumber(position.y)
 local offsetX,offsetY=(CONTAINER_OFFSET_X or 0)+8,(CONTAINER_OFFSET_Y or 70)+6
 local screenWidth=GetScreenWidth and GetScreenWidth()or 1024
 local screenHeight=GetScreenHeight and GetScreenHeight()or 768
 local preferredScale=math.max(MIN_SCALE,math.min(MAX_SCALE,tonumber(settings.scale)or 100))/100
 local scale=math.min(preferredScale,math.max(.1,(screenWidth-(x and 12 or offsetX)-12)/width),math.max(.1,(screenHeight-(y and 12 or offsetY)-12)/height))
 panel:SetScale(scale);panel:ClearAllPoints()
 panel:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',(x or -offsetX)/scale,(y or offsetY)/scale);panel:SetSize(width,height)
 panel.tray:ClearAllPoints();panel.tray:SetPoint('TOPLEFT',panel,'TOPLEFT',gridX-5,-GRID_TOP+6)
 panel.tray:SetSize(columns*PITCH+7,gridHeight+8)
 panel.headingCount=groups and #groups or 0
 for i,heading in ipairs(panel.headings)do heading:Hide()end
 for i,group in ipairs(groups or {})do
  local heading=panel.headings[i]
  if not heading then
   heading=panel.tray:CreateFontString(nil,'OVERLAY');C.Font(heading,12,'OUTLINE')
   heading:SetJustifyH('LEFT');heading:SetTextColor(1,.82,.32)
   panel.headings[i]=heading
  end
  heading:ClearAllPoints();heading:SetPoint('TOPLEFT',panel,'TOPLEFT',gridX+group.x,-GRID_TOP-group.y)
  heading:SetSize(group.width,16);heading:SetText(group.label);heading:Show()
 end
 U.columns=columns
 local slotPosition,specialtyCount=0,0
 for index,id in ipairs(order)do
  local frame=U.bags[id]
  local bagIcon=panel.bagIcons[id]
  local family=updateBag(id)
  updateBagIcon(bagIcon,id)
  styleBagIcon(bagIcon,family)
  bagIcon:SetPoint('TOPLEFT',panel,'TOPLEFT',12+(index-1)*27,-59)
  bagIcon:Show()
  if frame then
   local record=held[frame]
   if not record then
    record={slots={},hidden={},mouse=frame:IsMouseEnabled()}
    if frame.GetFrameStrata then
     record.strata,record.level=frame:GetFrameStrata(),frame:GetFrameLevel()
     frame:SetFrameStrata(panel:GetFrameStrata());frame:SetFrameLevel(panel:GetFrameLevel()+2)
    end
    held[frame]=record;frame:EnableMouse(false)
   end
   record.family=family
   local name=frame:GetName()
   for _,part in ipairs(art)do mask(record,_G[name..part])end
   mask(record,frame.epochBagAffinity);mask(record,frame.epochBagOrganize)
   -- Native container frame suffixes run bottom-right to top-left. Use
   -- their original logical slot order in the unified grid.
   for slot=1,frame.size do
    local button=_G[name..'Item'..(frame.size+1-slot)]
    local state=record.slots[button]
    if not state then state=positionState(button);record.slots[button]=state end
    local pos=positions and positions[slotPosition+1]
    local x=gridX+(pos and pos.x or (slotPosition%columns)*PITCH)
    local y=-GRID_TOP-(pos and pos.y or math.floor(slotPosition/columns)*PITCH)
    placeWidget(button,'TOPLEFT',panel,'TOPLEFT',x,y)
    styleSlotFace(button,state,family)
    if family>0 then specialtyCount=specialtyCount+1;markSpecialty(button,specialtyCount,family)end
    slotPosition=slotPosition+1
   end
  end
 end
 for i=specialtyCount+1,#specialtyMarks do specialtyMarks[i]:Hide()end
 panel:Show();U.open=true;totalReadout();connectHeader(U.bags[0])
 if E.Setup and E.Setup.AttachUnifiedBag then E.Setup.AttachUnifiedBag()end
 if U.hoverBag~=nil then U.HighlightBag(U.hoverBag)end
 if InCombatLockdown()then panel.sort:Disable()else panel.sort:Enable()end
 if panel.destroy then
  if InCombatLockdown()then panel.destroy:Disable()else panel.destroy:Enable()end
 end
end
refresh=function()
 driver:SetScript('OnUpdate',nil)
 if not enabled or (panel and panel.movingBag)then return end
 local any=false
 for id=0,LAST do if nativeFrame(id)then any=true;break end end
 if not any then stop();return end
 if U.open then
  for id in pairs(U.closed)do
   local sameBag=id==0 or U.equipped[id]==equippedBag(id)
   if sameBag and not nativeFrame(id)and U.sizes[id]==GetContainerNumSlots(id)and U.sizes[id]>0 then U.Close();return end
  end
 end
 wipe(U.closed)
 U.syncing=true
 local total=0
 for id=0,LAST do
  local size=GetContainerNumSlots(id)
  local frame=nativeFrame(id)
  local changedBag=U.open and id>0 and U.equipped[id]~=equippedBag(id)
  if frame and frame.size~=size and (size==0 or (not hasSplit()and(changedBag or cursorFree())))then
   CloseBag(id);frame=nil
  end
  if not frame and size>0 then OpenBag(id);frame=nativeFrame(id)end
  U.bags[id]=frame;U.sizes[id]=frame and frame.size or 0
  total=total+U.sizes[id]
 end
 U.syncing=false
 if total==0 then stop();return end
 local settings=E.Settings('bags').unified
 if U.open and settings.categories and (hasSplit()or not cursorFree())then U.deferred=true;return end
 U.deferred=nil
 for _,frame in pairs(U.bags)do
  local button=_G[frame:GetName()..'Item1']
  if not button then stop();return end
  if InCombatLockdown()and((frame.IsProtected and frame:IsProtected())or(button.IsProtected and button:IsProtected()))then return end
  observe(frame)
 end
 layout(total,settings)
end
local function enableHooks()
 if hooked then return end
 hooked=true
 hooksecurefunc('ContainerFrame_GenerateFrame',function(frame,_,id)
  if carried(id)then observe(frame);request()end
 end)
 hooksecurefunc('ContainerFrame_Update',function(frame)
  local record=held[frame]
  if record then for button,state in pairs(record.slots)do styleSlotFace(button,state,record.family)end end
 end)
 hooksecurefunc('updateContainerFrameAnchors',function()if U.open then request()end end)
 if StackSplitFrame then StackSplitFrame:HookScript('OnHide',function()if U.open then request()end end)end
 if type(ManageBackpackTokenFrame)=='function'then
  hooksecurefunc('ManageBackpackTokenFrame',function()if U.open then request()end end)
 end
end
function U.Apply()
 local state=E.Settings('bags')
 local previous=enabled==true
 enabled=E.ModuleEnabled('bags')and state.unified and state.unified.enabled==true
 if enabled then enableHooks();request()
 else driver:SetScript('OnUpdate',nil);stop()end
 for _,event in ipairs(events)do if enabled then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
 if previous~=(enabled==true)and E.Interface and E.Interface.OnUnifiedBagModeChanged then E.Interface.OnUnifiedBagModeChanged()end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:RegisterEvent('GET_ITEM_INFO_RECEIVED')
driver:SetScript('OnEvent',function(_,event,id)
 if event=='PLAYER_LOGIN'then U.Apply();return end
 if not enabled then return end
 if nativeBagDrag and cursorFree()then clearBagDrag()end
 if event=='GET_ITEM_INFO_RECEIVED'then
  if U.waiting then U.RefreshCategories()end
 elseif event=='BAG_UPDATE'then
  if U.open and carried(id)then
   U.RefreshCategories()
   if GetContainerNumSlots(id)~=U.sizes[id]then request()
   else
    if id>0 and not U.closed[id] then updateBagIcon(panel.bagIcons[id],id)end
    local previous=U.families[id]
    if updateBag(id)~=previous then request()end
    totalReadout()
   end
  end
 elseif event=='UNIT_INVENTORY_CHANGED'then
  if U.open and id=='player'then
   for bag=1,LAST do
    if equippedBag(bag)~=U.equipped[bag] then request();break end
   end
  end
 elseif event=='CURSOR_UPDATE'then
  if U.open and cursorFree()then
   if U.deferred then request()end
   for bag=0,LAST do if GetContainerNumSlots(bag)~=U.sizes[bag]then request();break end end
  end
 else
  if U.open then request()end
 end
end)
local prior=B.ApplySettings
B.ApplySettings=function(...)local a,b=prior(...);U.Apply();return a,b end
local schema=C.schemas.bags
table.insert(schema.sections,1,{id='unified',title='Bag layout',fields={
 {key='unified.enabled',label='Use one carried-bag window',type='toggle',default=false,
  tooltip='Display and sort carried bags as one inventory. Drag the bag icons to change the grid and sort order. Saved affinities apply in separate bags. Specialty bags retain their item restrictions.'},
 {key='unified.categories',label='Show categories',type='toggle',default=false,visibleWhen={key='unified.enabled',equals=true},
  tooltip='Group carried items visually and pause automatic bag sorting. Right-click the grid button in One Bag to split sets or materials.'},
 {key='unified.columns',label='Bag width (slots)',type='range',min=3,max=18,step=1,default=3,valueLabels={[3]='Auto'},
  visibleWhen={key='unified.enabled',equals=true},tooltip='Sets the total width in slots. Categories share rows and adjust their widths to fit. Auto sizes the window for your inventory.'},
 {module='itemrack',key='bagDowngrades',type='toggle',default=true,label='Gold badges for gear outside saved sets',
  tooltip='With Gear Rack enabled and at least one saved set, mark sellable equipment outside your sets in both bag views. This never sells or marks items as junk.'},
 {key='backgroundOpacity',label='Background opacity',type='range',min=0,max=100,step=1,default=100,stableDrag=true,
  tooltip='Changes bag and bank artwork and borders while keeping item icons and text readable.'},
}})
end

