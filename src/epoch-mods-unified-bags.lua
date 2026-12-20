-- Present the client's existing carried and bank slots in separate windows. Each button
-- keeps its native parent, ID, scripts, stock updates and interaction rules.
do
local E=EpochModsStormscion
local B,C=E.Bags,E.CPA
if not B or not C then return end
local U={bags={},sizes={},free={},families={},closed={},equipped={}}
B.Unified=U
local panel,enabled,refresh,hooked
local categoryView
local bank={sizes={},opened={},slots={}}
-- Raise across strata only while both windows are visible. Either can open first.
local lootStrata
local function raiseLoot(frame)
 if not U.open or not frame or not frame:IsShown()or lootStrata then return end
 local original=frame:GetFrameStrata()
 if original=='FULLSCREEN'or original=='FULLSCREEN_DIALOG'or original=='TOOLTIP'then return end
 lootStrata=original
 frame:SetFrameStrata('FULLSCREEN')
end
local function restoreLoot(frame)
 if not lootStrata then return end
 if frame:GetFrameStrata()=='FULLSCREEN'then frame:SetFrameStrata(lootStrata)end
 lootStrata=nil
end
if LootFrame and LootFrame.HookScript then
 LootFrame:HookScript('OnShow',raiseLoot)
 LootFrame:HookScript('OnHide',restoreLoot)
end
local dragBag,nativeBagDrag,dragGhost
local held={}
local specialtyMarks={}
local watched={}
local driver=CreateFrame('Frame')
U.driver=driver
local LAST=NUM_BAG_SLOTS or 4
local BANK_ID=BANK_CONTAINER or -1
local LAST_BANK=LAST+(NUM_BANKBAGSLOTS or 7)
local BANK_GRID_TOP=42
local PITCH=40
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
local bankEvents={'BANKFRAME_OPENED','BANKFRAME_CLOSED','PLAYERBANKSLOTS_CHANGED','PLAYERBANKBAGSLOTS_CHANGED'}
if E.Profiles then E.Profiles.RegisterDefaults('bags',{backgroundOpacity=100,unified={enabled=false,columns=3,scale=100,categories=false,alignedRows=false,hearthstoneFirst=true,splitSets=false,splitMaterials=false}})end
function U.Categorized()
 local s=E.Settings('bags').unified
 return s and s.enabled and s.categories
end
local function carried(id)return type(id)=='number'and id>=0 and id<=LAST end
local function bankBag(id)return type(id)=='number'and id>LAST and id<=LAST_BANK end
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
 if state.strata then widget:SetFrameStrata(state.strata);widget:SetFrameLevel(state.level)end
end
local function placeWidget(widget,left,relative,right,x,y,surface)
 local parent=widget:GetParent()
 local scale=(surface or panel):GetEffectiveScale()/parent:GetEffectiveScale()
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
 if panel then
  C.SetBagBackgroundOpacity(panel,opacity)
  C.SetBagBackgroundOpacity(panel.tray,opacity)
 end
 if bank.frame then
  C.SetBagBackgroundOpacity(bank.frame,opacity)
  C.SetBagBackgroundOpacity(bank.frame.tray,opacity)
 end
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
 categoryView,U.waiting,U.deferred=nil,nil,nil
 U.hoverBag=nil
 clearBagDrag()
 releaseHeader()
 for frame,record in pairs(held)do if not record.bank then releaseFrame(frame)end end
 if panel then panel:Hide()end
 U.open=false
 wipe(U.bags);wipe(U.sizes);wipe(U.free);wipe(U.closed);wipe(U.equipped)
end
local function request()
 if enabled and not U.syncing and not U.closing and not bank.syncing then driver:SetScript('OnUpdate',refresh)end
end
local function regroupCarried()
 if U.open and U.Categorized()then categoryView=nil;request()end
end
local function regroupBank()
 if bank.frame and bank.frame:IsShown()and U.Categorized()then bank.view=nil;request()end
end
function U.RefreshCategories()
 regroupCarried();regroupBank()
end
local function nativeFrame(id)
 local index=IsBagOpen(id)
 return type(index)=='number'and _G['ContainerFrame'..index]or nil
end
local function stopBank(closeOpened)
 bank.syncing=true
 for frame,record in pairs(held)do if record.bank then releaseFrame(frame)end end
 for button,state in pairs(bank.slots)do restorePosition(button,state)end
 wipe(bank.slots);wipe(bank.sizes)
 if bank.frame then bank.frame:Hide()end
 if closeOpened then
  for id,opened in pairs(bank.opened)do if opened and nativeFrame(id)then CloseBag(id)end end
 end
 wipe(bank.opened)
 bank.view,bank.deferred,bank.syncing=nil,nil,nil
end
local function frameHidden(frame)
 local id=frame:GetID()
 if coin and coin:GetParent()==frame then restorePosition(coin,coinState);coin=nil;coinState=nil end
 if token and token:GetParent()==frame then restorePosition(token,tokenState);token=nil;tokenState=nil end
 releaseFrame(frame)
 if carried(id)and enabled and not U.closing and not U.syncing then
  U.closed[id]=true;request()
 elseif bankBag(id)and BankFrame and BankFrame:IsShown()then
  request()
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
 if bank.frame and bank.frame:IsShown()then request()end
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
 -- Target the equipment slot itself. PutItemInBag can store the replacement inside it.
 PickupInventoryItem(button:GetID())
 request()
end
local function equippedBag(bag)
 return GetInventoryItemLink('player',ContainerIDToInventoryID(bag)) or false
end
local function readyForBagChange(bag,expected)
 return U.open and canMoveBag()and cursorFree()and not B.MerchantActionsPending()
  and not UnitIsDeadOrGhost('player')and equippedBag(bag)==expected
end
function U.RemoveEmptyBag(bag,expected,dest,slot)
 if not readyForBagChange(bag,expected)or dest==bag or GetContainerItemInfo(dest,slot)
  or GetContainerNumFreeSlots(bag)~=GetContainerNumSlots(bag)then return end
 local inventory=ContainerIDToInventoryID(bag)
 PickupBagFromSlot(inventory)
 if GetCursorInfo()=='item'then PickupContainerItem(dest,slot)end
 if not cursorFree()then ClearCursor()end
 request()
end
local function replaceBag(bag,expected,source,slot,link)
 if not readyForBagChange(bag,expected)or GetContainerItemLink(source,slot)~=link then return end
 local _,_,locked=GetContainerItemInfo(source,slot)
 if C.IsClientFlag(locked)then return end
 -- A bag cannot be swapped with an item inside itself. Stage it outside
 -- first, leaving the actual equip for a fresh click after the slot unlocks.
 local dest,index
 if source==bag then
  for id=0,LAST do
   local free,family=GetContainerNumFreeSlots(id)
   if id~=bag and free and free>0 and (family or 0)==0 then
    for pos=1,GetContainerNumSlots(id)do
     if not GetContainerItemInfo(id,pos)then dest,index=id,pos;break end
    end
   end
   if dest then break end
  end
  if not dest then E.Print('Free one slot in another regular bag first.');return end
 end
 PickupContainerItem(source,slot)
 local kind,id=GetCursorInfo()
 if kind=='item'and id==tonumber(link:match('item:(%d+)'))then
  if dest then
   PickupContainerItem(dest,index)
   if cursorFree()then E.Print('Select the replacement again after it moves out of this bag.')end
  else
   PickupInventoryItem(ContainerIDToInventoryID(bag))
  end
 end
 if not cursorFree()then ClearCursor()end
 request()
end
local bagMenu
function U.OpenBagMenu(button)
 if not canMoveBag()or not cursorFree()then return end
 local bag=button.bag
 local expected=equippedBag(bag)
 if not bagMenu then bagMenu=CreateFrame('Frame','StormUIBagSlotMenu',UIParent,'UIDropDownMenuTemplate')end
 UIDropDownMenu_Initialize(bagMenu,function(_,level)
  local function add(text,action,icon)
   local info=UIDropDownMenu_CreateInfo()
   info.text,info.func,info.icon,info.notCheckable=text,action,icon,true
   info.isTitle=not action
   UIDropDownMenu_AddButton(info,level)
  end
  add(expected and 'Replace bag with' or 'Equip bag')
  local found=false
  for source=0,LAST do
   for slot=1,GetContainerNumSlots(source)do
    local link=GetContainerItemLink(source,slot)
    if link then
     local name,_,_,_,_,_,_,_,loc,icon=GetItemInfo(link)
     if loc=='INVTYPE_BAG'or loc=='INVTYPE_QUIVER'then
      found=true
      add(name..(source==bag and ' (move out first)'or ''),function()replaceBag(bag,expected,source,slot,link)end,icon)
     end
    end
   end
  end
  if not found then add('No spare bags in inventory')end
  if expected then
   add('Empty contents',function()if readyForBagChange(bag,expected)then B.EmptyBag(bag)end end)
   add('Remove bag',function()if readyForBagChange(bag,expected)then B.EmptyBag(bag,true)end end)
  end
 end,'MENU')
 ToggleDropDownMenu(1,nil,bagMenu,button,0,0)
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
 if key=='hearthstoneFirst'then settings[key]=settings[key]==false else settings[key]=not settings[key]end
 if key=='categories'and settings.categories then
  if B.AutoSort then B.AutoSort.ManualInput(false);B.AutoSort.ManualInput(true)end
  if B.IsOrganizing()then B.InterruptAutomaticSort()end
 end
 if key=='categories'and B.RefreshBagControls then B.RefreshBagControls()end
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
    if key=='hearthstoneFirst'then info.checked=info.checked~=false end
    info.func=function()toggleCategory(key)end
    UIDropDownMenu_AddButton(info,level)
   end
   add('categories','Show categories')
   if U.Categorized()then
    local info=UIDropDownMenu_CreateInfo()
    info.text='Regroup now';info.notCheckable=true;info.func=categoryMenu.regroup
    UIDropDownMenu_AddButton(info,level)
   end
   add('alignedRows','Align category rows')
   add('hearthstoneFirst','Hearthstone first')
   add('splitSets','Separate gear sets')
   add('splitMaterials','Separate material types')
  end,'MENU')
 end
 categoryMenu.regroup=bank.frame and button==bank.frame.categories and regroupBank or regroupCarried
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
  restoreLoot(LootFrame)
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
 local title=f:CreateFontString(nil,'OVERLAY');C.Font(title,13,'OUTLINE')
 title:SetText((GetBagName and GetBagName(0))or'Backpack');title:SetTextColor(1,.82,.15,1)
 title:SetJustifyH('LEFT');title:SetWordWrap(false)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-5,-4)
 f.close=close
 close:SetScript('OnClick',U.Close)
 local categories=E.CreateToolbarButton(f,'categories');categories:SetPoint('RIGHT',close,'LEFT',-2,0)
 categories:RegisterForClicks('LeftButtonUp','RightButtonUp')
 categories:SetScript('OnClick',function(self,button)
  if button=='RightButton'then openCategoryMenu(self)else toggleCategory('categories')end
 end)
 categories:SetScript('OnEnter',function(self)
  tip(self,U.Categorized()and 'Switch to grid' or 'Show categories',U.Categorized()and
   'Slots stay put until you reopen the bag. Right-click to regroup now or change the layout.'or
   'Group items without moving them. Right-click for layout options.')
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
   button:SetScript('OnClick',function(self,click)if click=='RightButton'then U.OpenBagMenu(self)else equipBag(self)end end)
  end
  button:SetScript('OnEnter',function(self)
   U.HighlightBag(bag)
   local slots=GetContainerNumSlots(bag)or 0
   local name=(GetBagName and GetBagName(bag))or ('Bag '..bag)
   if slots>0 then name=name..(' |cffffff00(%d)|r'):format(slots)end
   local detail
   if bag>0 then
    detail=slots>0 and 'Right-click to replace, empty or remove this bag. Drop a new bag here to swap. Drag between bag icons to reorder.'or 'Right-click to choose a bag or drop one here to equip it.'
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
local function searchStatus(f,matches)
 if matches==0 then f.emptySearch:Show()else f.emptySearch:Hide()end
 for i=1,f.headingCount or 0 do
  if matches==0 then f.headings[i]:Hide()else f.headings[i]:Show()end
 end
end
function U.UpdateSearchResults(matches,bankMatches)
 if bank.frame then searchStatus(bank.frame,bankMatches)end
 if not panel or not U.open then return end
 searchStatus(panel,matches)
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
 if search then placeWidget(search,'RIGHT',panel,'TOPRIGHT',-panel.searchRight,-panel.toolsY)end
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
local sections={hearth={'0','Travel'},quest={'1','Quests'},sets={'2','Sets'},equipment={'3','Equipment'},
 consumables={'4','Consumables'},profession={'5','Professions'},misc={'6','Other'},
 review={'6r','Review'},vendor={'6v','Vendor'},junk={'7','Junk'},empty={'8','Free slots'}}
-- Split a band into columns or stacked sections. Prefer level bottoms beside
-- each other and matching right edges between stacked sections when layouts
-- have the same total height. Bound the search for split sets and materials.
local sectionPlan
local function headingColumns(g)
 return g.label and #g.label<=10 and 2 or 3
end
local function planSections(groups,columns,aligned)
 local n=#groups
 local plan={columns=columns,aligned=aligned}
 for i,g in ipairs(groups)do
  plan[i]={count=#g,min=headingColumns(g)}
 end
 local memo={}
 local function solve(first,last,width)
  local id=((first-1)*n+last)*(columns+1)+width
  local node=memo[id]
  if node then return node end
  node={height=math.huge,alignment=math.huge,topWidth=0,bottomWidth=0}
  memo[id]=node
  if first==last then
   if width<plan[first].min then return node end
   node.index=first;node.usedWidth=math.min(width,math.max(plan[first].min,plan[first].count))
   node.height=19+math.ceil(plan[first].count/width)*PITCH
   node.alignment,node.topWidth,node.bottomWidth=0,node.usedWidth,node.usedWidth
   return node
  end
  local function better(height,alignment)
   return height<node.height or height==node.height and alignment<node.alignment
  end
  for cut=first,last-1 do
   -- Aligned mode starts a new full-width band instead of nesting a
   -- shorter section underneath one of its neighbours.
   if not aligned then
    local top=solve(first,cut,width)
    local bottom=solve(cut+1,last,width)
    local height=top.height+bottom.height
    local alignment=top.alignment+bottom.alignment+
     math.abs(top.bottomWidth-bottom.topWidth)*PITCH
    if better(height,alignment)then
     node.height,node.a,node.b,node.left,node.dy=height,top,bottom,nil,top.height
     node.alignment,node.topWidth,node.bottomWidth=alignment,top.topWidth,bottom.bottomWidth
     node.usedWidth=math.max(top.usedWidth,bottom.usedWidth)
    end
   end
   for left=2,width-2 do
    local a=solve(first,cut,left)
    local b=solve(cut+1,last,width-left)
    local height=math.max(a.height,b.height)
    local alignment=height<math.huge and a.alignment+b.alignment+height-math.min(a.height,b.height) or math.huge
    if better(height,alignment)then
     node.height,node.a,node.b,node.left,node.dy=height,a,b,left,0
     node.alignment,node.topWidth=alignment,left+b.topWidth
     node.bottomWidth=a.height>b.height and a.bottomWidth or left+b.bottomWidth
     node.usedWidth=left+b.usedWidth
    end
   end
  end
  return node
 end
 -- Carry the column width across each stack, including its shorter headings.
 local function place(node,x,y,width)
  if node.index then
   local slot=plan[node.index]
   slot.x,slot.y,slot.span=x,y,width
  elseif node.left then
   place(node.a,x,y,node.left)
   place(node.b,x+node.left*PITCH,y,width-node.left)
  else
   place(node.a,x,y,width)
   place(node.b,x,y+node.dy,width)
  end
 end
 local bands={[n+1]={height=0,alignment=0}}
 for first=n,1,-1 do
  for last=first,math.min(first+7,n)do
   local band=solve(first,last,columns)
   local tail=bands[last+1]
   local height=band.height+tail.height
   local alignment=band.alignment+tail.alignment
   if tail.node then alignment=alignment+math.abs(band.bottomWidth-tail.node.topWidth)*PITCH end
   local best=bands[first]
   if not best or height<best.height or height==best.height and alignment<best.alignment then
    bands[first]={node=band,next=last+1,height=height,alignment=alignment}
   end
  end
 end
 local first,y=1,0
 while first<=n do
  local band=bands[first]
  place(band.node,0,y,band.node.usedWidth)
  first,y=band.next,y+band.node.height
 end
 plan.height=y
 return plan
end
function U.PackSections(groups,columns,aligned)
 local plan=sectionPlan
 if plan and plan.columns==columns and plan.aligned==aligned and #plan==#groups then
  for i,g in ipairs(groups)do
   if plan[i].count~=#g or plan[i].min~=headingColumns(g)then plan=nil;break end
  end
 else plan=nil end
 if not plan then plan=planSections(groups,columns,aligned);sectionPlan=plan end
 for i,g in ipairs(groups)do
  local slot=plan[i]
  g.x,g.y,g.span,g.width=slot.x,slot.y,slot.span,slot.span*PITCH-4
  for n,item in ipairs(g)do
   item.x=slot.x+(n-1)%slot.span*PITCH
   item.y=slot.y+19+math.floor((n-1)/slot.span)*PITCH
  end
 end
 return plan.height
end
local function categoryLayout(settings,columns,order,sizes)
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
 local waiting
 for _,bag in ipairs(order)do
  for slot=1,sizes[bag]or 0 do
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
    if item.id==6948 and settings.hearthstoneFirst~=false then add(item,'hearth')
    elseif set then add(item,'sets',settings.splitSets and set)
    elseif action and item.category~='quest'then add(item,action)
    elseif item.category=='profession'and settings.splitMaterials and sub and sub~=''then add(item,'profession',sub)
    elseif item.category=='misc'and q==0 and value and value>0 then add(item,'vendor')
    else add(item,item.category)end
    if not name then waiting=true end
   elseif icon then add(item,'misc');waiting=true
   else add(item,'empty')end
  end
 end
 table.sort(groups,function(a,b)return a.key<b.key end)
 local function less(a,b)return B.ItemLess(a,b,profile)end
 for _,group in ipairs(groups)do
  if group.key~='8'then table.sort(group,less)end
 end
 return slots,groups,U.PackSections(groups,columns,settings.alignedRows),waiting
end
function U.CategoryLayout(settings,columns,order)
 local slots,groups,height,waiting=categoryLayout(settings,columns,order,U.sizes)
 U.waiting=waiting
 return slots,groups,height
end
-- Freeze coordinates, never inventory contents. Native buttons continue to
-- display and act on the current bag/slot, even when a sale leaves a hole.
local function displayCategories(settings,columns,order,sizes,view,buildLayout)
 if view and view.columns==columns and view.aligned==settings.alignedRows
  and view.sets==settings.splitSets and view.mats==settings.splitMaterials
  and view.hearth==settings.hearthstoneFirst and #view.order==#order then
  for i,bag in ipairs(order)do
   if view.order[i]~=bag or view.sizes[bag]~=sizes[bag]then view=nil;break end
  end
 else view=nil end
 if not view then
  local slots,groups,height,waiting=buildLayout(settings,columns,order,sizes)
  view={columns=columns,aligned=settings.alignedRows,sets=settings.splitSets,mats=settings.splitMaterials,
   hearth=settings.hearthstoneFirst,order={},sizes={},slots={},groups={},height=height,waiting=waiting}
  for i,bag in ipairs(order)do view.order[i]=bag;view.sizes[bag]=sizes[bag]end
  for i,item in ipairs(slots)do view.slots[i]={x=item.x,y=item.y}end
  for i,g in ipairs(groups)do
   -- Empty slots can fill with purchases and loot before the next regroup.
   view.groups[i]={label=g.key=='8'and 'New / free'or g.label,x=g.x,y=g.y,width=g.width,
    height=19+math.ceil(#g/g.span)*PITCH}
  end
 end
 return view
end
function U.DisplayCategories(settings,columns,order)
 categoryView=displayCategories(settings,columns,order,U.sizes,categoryView,U.CategoryLayout)
 return categoryView.slots,categoryView.groups,categoryView.height
end
local sectionEdge={edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1}
local function drawSections(f,groups,x,top)
 f.headingCount=groups and #groups or 0
 for i=f.headingCount+1,#f.headings do f.headings[i]:Hide()end
 for i,g in ipairs(groups or {})do
  local outline=f.headings[i]
  if not outline then
   outline=CreateFrame('Frame',nil,f.tray)
   outline:EnableMouse(false);outline:SetBackdrop(sectionEdge)
   outline:SetBackdropBorderColor(.85,.74,.53,.26)
   local label=outline:CreateFontString(nil,'OVERLAY');C.Font(label,12,'OUTLINE')
   label:SetJustifyH('LEFT');label:SetTextColor(1,.82,.32)
   label:SetPoint('TOPLEFT',outline,'TOPLEFT',3,-2)
   outline.label=label;f.headings[i]=outline
  end
  outline:ClearAllPoints();outline:SetPoint('TOPLEFT',f,'TOPLEFT',x+g.x-2,2-top-g.y)
  outline:SetSize(g.width+3,g.height-1)
  outline.label:SetSize(g.width-2,16);outline.label:SetText(g.label);outline:Show()
 end
end
-- The bag buttons already show the backpack. Wrap only if space is tight.
function U.HeaderLayout(width,actions,searchWidth)
 local bagsRight=12+LAST*27+24
 local gap=width-actions-bagsRight-(searchWidth>0 and searchWidth+12 or 0)
 if gap<16 then return 69,46,11,12,width-actions-18 end
 return 43,20,actions+12,bagsRight+8,gap-16
end
local function slotColumns(total,settings)
 local nearest=math.ceil(math.sqrt(total*(settings.categories and 1.7 or 1)))
 local preferred=math.floor(tonumber(settings.columns)or 3)
 return math.max(4,math.min(18,preferred<=3 and nearest or preferred))
end
local function layout(total,settings)
 if not panel then
  panel=build();U.frame=panel
  U.ApplyBackgroundOpacity(B.BackgroundOpacity())
 end
 local columns=slotColumns(total,settings)
 local width=math.max(285,columns*PITCH+22)
 local order=B.UnifiedBagOrder(settings)
 local gridHeight=math.ceil(total/columns)*PITCH
 local positions,groups
 if settings.categories then
  positions,groups,gridHeight=U.DisplayCategories(settings,columns,order)
  panel.sort:Hide()
 else panel.sort:Show();categoryView=nil;U.waiting=nil end
 local nextButton=settings.categories and panel.categories or panel.sort
 if panel.destroy then
  panel.destroy:ClearAllPoints();panel.destroy:SetPoint('RIGHT',nextButton,'LEFT',-2,0)
 end
 local actions=5+panel.close:GetWidth()+panel.categories:GetWidth()+2
 if not settings.categories then actions=actions+panel.sort:GetWidth()+2 end
 if panel.destroy then actions=actions+panel.destroy:GetWidth()+2 end
 local box=B.QoL and B.QoL.searchBox
 local gridTop,toolsY,searchRight,titleX,titleWidth=U.HeaderLayout(width,actions,box and box:GetWidth()or 120)
 panel.toolsY,panel.searchRight=toolsY,searchRight
 panel.title:ClearAllPoints();panel.title:SetPoint('LEFT',panel,'TOPLEFT',titleX,-20)
 if titleWidth>=76 then panel.title:SetWidth(titleWidth);panel.title:Show()else panel.title:Hide()end
 local watch=watchedTokens(U.bags[0])
 local footer=(watch and watch:IsShown())and 55 or 34
 local height=gridTop+gridHeight+footer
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
 panel.tray:ClearAllPoints();panel.tray:SetPoint('TOPLEFT',panel,'TOPLEFT',gridX-5,-gridTop+6)
 panel.tray:SetSize(columns*PITCH+7,gridHeight+8)
 drawSections(panel,groups,gridX,gridTop)
 U.columns=columns
 local slotPosition,specialtyCount=0,0
 for index,id in ipairs(order)do
  local frame=U.bags[id]
  local bagIcon=panel.bagIcons[id]
  local family=updateBag(id)
  updateBagIcon(bagIcon,id)
  styleBagIcon(bagIcon,family)
  bagIcon:SetPoint('TOPLEFT',panel,'TOPLEFT',12+(index-1)*27,12-toolsY)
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
    local y=-gridTop-(pos and pos.y or math.floor(slotPosition/columns)*PITCH)
    placeWidget(button,'TOPLEFT',panel,'TOPLEFT',x,y)
    styleSlotFace(button,state,family)
    if family>0 then specialtyCount=specialtyCount+1;markSpecialty(button,specialtyCount,family)end
    slotPosition=slotPosition+1
   end
  end
 end
 for i=specialtyCount+1,#specialtyMarks do specialtyMarks[i]:Hide()end
 panel:Show();U.open=true;totalReadout();connectHeader(U.bags[0])
 raiseLoot(LootFrame)
 if E.Setup and E.Setup.AttachUnifiedBag then E.Setup.AttachUnifiedBag()end
 if U.hoverBag~=nil then U.HighlightBag(U.hoverBag)end
 if InCombatLockdown()then panel.sort:Disable()else panel.sort:Enable()end
 if panel.destroy then
  if InCombatLockdown()then panel.destroy:Disable()else panel.destroy:Enable()end
 end
end
local function refreshCarried()
 if panel and panel.movingBag then return end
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
  if changedBag then categoryView=nil end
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
local function buildBank()
 local f=CreateFrame('Frame','StormUIUnifiedBank',UIParent)
 f:SetFrameStrata('DIALOG');f:SetFrameLevel(30);f:EnableMouse(true)
 C.SetBagPanelAppearance(f,true)
 local tray=CreateFrame('Frame',nil,f);tray:SetFrameLevel(f:GetFrameLevel());tray:EnableMouse(false)
 C.SetBagInsetAppearance(tray,true)
 f.tray,f.headings=tray,{}
 f.emptySearch=tray:CreateFontString(nil,'OVERLAY')
 C.Font(f.emptySearch,12,'OUTLINE');f.emptySearch:SetPoint('CENTER',tray,'CENTER')
 f.emptySearch:SetText('No matching items in bank');f.emptySearch:Hide()
 local title=f:CreateFontString(nil,'OVERLAY');C.Font(title,13,'OUTLINE')
 title:SetPoint('TOPLEFT',f,'TOPLEFT',14,-15);title:SetText(BANK or 'Bank');title:SetTextColor(1,.82,.15)
 local categories=E.CreateToolbarButton(f,'categories')
 categories:SetPoint('TOPRIGHT',f,'TOPRIGHT',-8,-7);categories:RegisterForClicks('LeftButtonUp','RightButtonUp')
 categories:SetScript('OnClick',function(self,button)
  if button=='RightButton'then openCategoryMenu(self)else toggleCategory('categories')end
 end)
 categories:SetScript('OnEnter',function(self)
  tip(self,U.Categorized()and 'Switch to grid'or'Show categories','Right-click for layout options.')
 end)
 f.categories=categories
 f:Hide()
 return f
end
local function bounds(frame)
 local left,bottom,width,height=frame:GetRect()
 if not left then return end
 local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
 return left*scale,(left+width)*scale,bottom*scale,(bottom+height)*scale
end
local function placeBankPanel(f,width,height,settings)
 local sl,sr,sb,st=bounds(UIParent)
 local nl,nr,nb,nt=bounds(BankFrame)
 if not nr then return false end
 local preferred=math.max(MIN_SCALE,math.min(MAX_SCALE,tonumber(settings.scale)or 100))/100
 local best,clear
 local cl,cr,cb,ct
 if U.open then cl,cr,cb,ct=bounds(panel)end
 local function fit(l,r,b,t)
  if r<=l or t<=b then return end
  local scale=math.min(preferred,(r-l)/width,(t-b)/height)
  return {x=l,y=math.min(t,math.max(b+height*scale,nt)),scale=scale}
 end
 local function consider(l,r,b,t)
  local candidate=fit(l,r,b,t)
  if not candidate then return end
  if not best or candidate.scale>best.scale then best=candidate end
  local spaces={{l,r,b,t}}
  if cl and cl<r and cr>l and cb<t and ct>b then
   spaces={{l,cl-8,b,t},{cr+8,r,b,t},{l,r,b,cb-8},{l,r,ct+8,t}}
  end
  for _,space in ipairs(spaces)do
   local available=fit(unpack(space))
   if available and (not clear or available.scale>clear.scale)then clear=available end
  end
 end
 consider(nr+8,sr-8,sb+8,st-8)
 consider(sl+8,nl-8,sb+8,st-8)
 consider(sl+8,sr-8,sb+8,nb-8)
 consider(sl+8,sr-8,nt+8,st-8)
 if not best then return false end
 local pos=clear and clear.scale>=best.scale*.75 and clear or best
 f:SetScale(pos.scale);f:ClearAllPoints()
 f:SetPoint('TOPLEFT',UIParent,'TOPLEFT',(pos.x-sl)/pos.scale,(pos.y-st)/pos.scale)
 f:SetSize(width,height)
 return true
end
local function bankSlots()
 local order,buttons={BANK_ID},{}
 bank.sizes[BANK_ID]=NUM_BANKGENERIC_SLOTS or 28
 for slot=1,bank.sizes[BANK_ID]do
  local button=_G['BankFrameItem'..slot]
  if not button then return end
  buttons[#buttons+1]=button
 end
 bank.syncing=true
 local changed
 for id=LAST+1,LAST_BANK do
  local size,frame=GetContainerNumSlots(id),nativeFrame(id)
  if size>0 and bank.opened[id]==nil then bank.opened[id]=not frame end
  if frame and frame.size~=size then CloseBag(id);frame=nil;changed=true end
  if size>0 and not frame then
   OpenBag(id);frame=nativeFrame(id)
   if frame then changed=true end
  end
  bank.sizes[id]=frame and frame.size or 0
  if frame then
   order[#order+1]=id
   observe(frame)
   local name=frame:GetName()
   for slot=frame.size,1,-1 do buttons[#buttons+1]=_G[name..'Item'..slot]end
  end
 end
 bank.syncing=false
 if changed and U.open then request()end
 return order,buttons
end
local function refreshBank(settings)
 if not BankFrame or not BankFrame:IsShown()then return end
 if bank.frame and bank.frame:IsShown()and (hasSplit()or not cursorFree())then bank.deferred=true;return end
 bank.deferred=nil
 local order,buttons=bankSlots()
 if not order then return end
 if InCombatLockdown()then
  for _,button in ipairs(buttons)do
   if button:IsProtected()or button:GetParent():IsProtected()then return end
  end
 end
 local columns=slotColumns(#buttons,settings)
 local positions,groups
 local height=math.ceil(#buttons/columns)*PITCH
 if settings.categories then
  bank.view=displayCategories(settings,columns,order,bank.sizes,bank.view,categoryLayout)
  positions,groups,height=bank.view.slots,bank.view.groups,bank.view.height
 else bank.view=nil end
 if not bank.frame then bank.frame=buildBank();U.ApplyBackgroundOpacity(B.BackgroundOpacity())end
 local f=bank.frame
 if not placeBankPanel(f,columns*PITCH+22,BANK_GRID_TOP+height+12,settings)then return end
 f.tray:SetPoint('TOPLEFT',f,'TOPLEFT',6,-BANK_GRID_TOP+6)
 f.tray:SetSize(columns*PITCH+7,height+8)
 drawSections(f,groups,11,BANK_GRID_TOP)
 for i,button in ipairs(buttons)do
  local parent=button:GetParent()
  if parent==BankFrame then
   if not bank.slots[button]then
    local state=positionState(button)
    state.strata,state.level=button:GetFrameStrata(),button:GetFrameLevel()
    bank.slots[button]=state
    button:SetFrameStrata(f:GetFrameStrata());button:SetFrameLevel(f:GetFrameLevel()+2)
   end
  else
   local record=held[parent]
   if not record then
    record={bank=true,slots={},hidden={},mouse=parent:IsMouseEnabled(),
     strata=parent:GetFrameStrata(),level=parent:GetFrameLevel()}
    held[parent]=record
    parent:SetFrameStrata(f:GetFrameStrata());parent:SetFrameLevel(f:GetFrameLevel()+2)
    parent:EnableMouse(false)
    for _,part in ipairs(art)do mask(record,_G[parent:GetName()..part])end
    mask(record,parent.epochBagAffinity);mask(record,parent.epochBagOrganize)
   end
   if not record.slots[button]then record.slots[button]=positionState(button)end
  end
  local pos=positions and positions[i]
  local x=pos and pos.x or (i-1)%columns*PITCH
  local y=pos and pos.y or math.floor((i-1)/columns)*PITCH
  placeWidget(button,'TOPLEFT',f,'TOPLEFT',11+x,-BANK_GRID_TOP-y,f)
 end
 f:Show()
 if search and search:GetText()~=''then
  local refreshSearch=search:GetScript('OnTextChanged')
  if refreshSearch then refreshSearch(search)end
 end
end
refresh=function()
 driver:SetScript('OnUpdate',nil)
 if not enabled then return end
 refreshCarried()
 refreshBank(E.Settings('bags').unified)
end
local function enableHooks()
 if hooked then return end
 hooked=true
 hooksecurefunc('ContainerFrame_GenerateFrame',function(frame,_,id)
  if carried(id)or bankBag(id)and BankFrame and BankFrame:IsShown()then observe(frame);request()end
 end)
 hooksecurefunc('ContainerFrame_Update',function(frame)
  local record=held[frame]
  if record and not record.bank then
   for button,state in pairs(record.slots)do styleSlotFace(button,state,record.family)end
  end
 end)
 local function refreshOpen()
  if U.open or BankFrame and BankFrame:IsShown()then request()end
 end
 hooksecurefunc('updateContainerFrameAnchors',refreshOpen)
 if StackSplitFrame then StackSplitFrame:HookScript('OnHide',refreshOpen)end
 if BankFrame then
  BankFrame:HookScript('OnShow',request)
  BankFrame:HookScript('OnHide',function()stopBank(false)end)
 end
 if type(ManageBackpackTokenFrame)=='function'then
  hooksecurefunc('ManageBackpackTokenFrame',function()if U.open then request()end end)
 end
end
function U.Apply()
 local state=E.Settings('bags')
 local previous=enabled==true
 enabled=E.ModuleEnabled('bags')and state.unified and state.unified.enabled==true
 if enabled then enableHooks();request()
 else driver:SetScript('OnUpdate',nil);stop();stopBank(true)end
 for _,event in ipairs(events)do if enabled then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
 for _,event in ipairs(bankEvents)do if enabled then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
 if previous~=(enabled==true)and E.Interface and E.Interface.OnUnifiedBagModeChanged then E.Interface.OnUnifiedBagModeChanged()end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:RegisterEvent('GET_ITEM_INFO_RECEIVED')
driver:SetScript('OnEvent',function(_,event,id)
 if event=='PLAYER_LOGIN'then U.Apply();return end
 if not enabled then return end
 if nativeBagDrag and cursorFree()then clearBagDrag()end
 if event=='GET_ITEM_INFO_RECEIVED'then
  if U.waiting then regroupCarried()end
  if bank.view and bank.view.waiting then regroupBank()end
 elseif event=='BANKFRAME_OPENED'or event=='PLAYERBANKBAGSLOTS_CHANGED'then
  request()
 elseif event=='BANKFRAME_CLOSED'then
  stopBank(false)
 elseif event=='PLAYERBANKSLOTS_CHANGED'then
  if bank.view then bank.view.waiting=nil end
  if id and id>(NUM_BANKGENERIC_SLOTS or 28)then request()end
 elseif event=='BAG_UPDATE'then
  if (id==BANK_ID or bankBag(id))and BankFrame and BankFrame:IsShown()then
   if bank.view then bank.view.waiting=nil end
   if bankBag(id)and GetContainerNumSlots(id)~=bank.sizes[id]then request()end
  end
  if U.open and carried(id)then
   -- Leave item updates to ContainerFrame_Update. A late cache event must
   -- not compact sold slots while the player is clicking through inventory.
   if categoryView then U.waiting=nil end
   if GetContainerNumSlots(id)~=U.sizes[id]or id>0 and equippedBag(id)~=U.equipped[id]then request()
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
  if bank.deferred and cursorFree()then request()end
  if U.open and cursorFree()then
   if U.deferred then request()end
   for bag=0,LAST do if GetContainerNumSlots(bag)~=U.sizes[bag]then request();break end end
  end
 else
  if U.open or BankFrame and BankFrame:IsShown()then request()end
 end
end)
local prior=B.ApplySettings
B.ApplySettings=function(...)local a,b=prior(...);U.Apply();return a,b end
local schema=C.schemas.bags
table.insert(schema.sections,1,{id='unified',title='Bag layout',fields={
 {key='unified.enabled',label='Use One Bag for inventory and bank',type='toggle',default=false,
  tooltip='Show carried inventory and bank storage in separate unified windows. Drag the carried bag icons to change their grid and sort order. Saved affinities apply in separate bags. Specialty bags retain their item restrictions.'},
 {key='unified.categories',label='Show categories',type='toggle',default=false,visibleWhen={key='unified.enabled',equals=true},
  tooltip='Slots stay put while the bag is open. Reopen it or right-click the grid button and choose Regroup now to fill gaps. Physical sorting stays paused.'},
 {key='unified.alignedRows',label='Align category rows',type='toggle',default=false,visibleWhen={key='unified.categories',equals=true},
  tooltip='Line up category headings in rows across the bag. Leave off for a more compact arrangement.'},
 {key='unified.hearthstoneFirst',label='Hearthstone first',type='toggle',default=true,visibleWhen={key='unified.categories',equals=true},
  tooltip='Show the Hearthstone in the top-left corner of the category view.'},
 {key='unified.columns',label='Bag width (slots)',type='range',min=3,max=18,step=1,default=3,valueLabels={[3]='Auto'},
  visibleWhen={key='unified.enabled',equals=true},tooltip='Sets the total width in slots. Categories share rows and adjust their widths to fit. Auto sizes the window for your inventory.'},
 {module='itemrack',key='bagDowngrades',type='toggle',default=true,label='Gold badges for gear outside saved sets',
  tooltip='With Gear Rack enabled and at least one saved set, mark sellable equipment outside your sets in both bag views. This never sells or marks items as junk.'},
 {key='backgroundOpacity',label='Background opacity',type='range',min=0,max=100,step=1,default=100,stableDrag=true,
  tooltip='Changes bag and bank artwork and borders while keeping item icons and text readable.'},
}})
end

