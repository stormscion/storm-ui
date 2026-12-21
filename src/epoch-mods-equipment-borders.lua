-- Gear-only quality borders on original-3.3.5 item slots. No provider edits,
-- secure attributes, polling loop, or changes to native quest/warning artwork.
do
local E=EpochModsStormscion
local Q={};E.EquipmentBorders=Q
if E.Profiles then E.Profiles.RegisterDefaults('bags',{excludeBagBarQualityBorders=true})end
local records={};local hooks={};local shownHooks={};local bankOpen=false
local driver=CreateFrame('Frame')
local ready,active,excludeBagBar=false,false,true
local questClass=GetAuctionItemClasses and select(12,GetAuctionItemClasses())
local inventoryEvents={'ADDON_LOADED','BAG_UPDATE','PLAYERBANKSLOTS_CHANGED','PLAYERBANKBAGSLOTS_CHANGED',
 'PLAYER_EQUIPMENT_CHANGED','UNIT_INVENTORY_CHANGED','GET_ITEM_INFO_RECEIVED'}
local function iconFor(button)
 local name=button.GetName and button:GetName()
 -- Stock named item art is authoritative; addon convenience fields can be
 -- rebound to decoration/highlight regions while bags are being organized.
 local icon=(name and(_G[name..'IconTexture']or _G[name..'Icon']))or button.icon or button.Icon
 if icon and not icon.epochQualityDecoration then return icon end
end
local function marker(button)
 local name=button.GetName and button:GetName()
 local t=button.IconQuestTexture or button.iconQuestTexture or(name and _G[name..'IconQuestTexture'])
 return t and t:IsShown()
end
local function hide(button)
 local r=records[button]
 if r and r.active then E.HideItemBorder(r.icon);r.active=false end
end
local function visible(button)
 if not button then return end
 if button.IsVisible and not button:IsVisible()then hide(button);return end
 return true
end
local function questInBag(bag,slot)
 if not GetContainerItemQuestInfo then return false end
 local quest,id=GetContainerItemQuestInfo(bag,slot)
 return quest==true or quest==1 or(type(id)=='number'and id>0)
end
local function paint(button,link,blocked,quest,inventory)
 if blocked or marker(button)or not link then hide(button);return end
 local buttonName=button.GetName and button:GetName()
 local bagButton=buttonName and(buttonName:match('^CharacterBag%d+Slot$')or buttonName:match('^BankFrameBag%d+Slot$')or buttonName=='MainMenuBarBackpackButton')
 if bagButton and excludeBagBar then hide(button);return end
 local name,_,quality,_,_,class,_,_,equip=GetItemInfo(link)
 if not name or quality==nil then Q.pending=true;hide(button);return end
 if not equip or equip==''or(not quest and questClass and class==questClass)then hide(button);return end
 local icon=iconFor(button)
 if not icon or not icon.GetWidth or not icon.GetHeight then hide(button);return end
 local width,height=button:GetWidth(),button:GetHeight()
 if width<=0 or height<=0 then Q.pending=true;hide(button);return end
 local r=records[button]
 if r and r.icon~=icon then E.HideItemBorder(r.icon);r.icon=icon;r.active=false end
 if not r then
  local iw,ih=icon:GetWidth(),icon:GetHeight()
  if iw<=0 or ih<=0 then Q.pending=true;hide(button);return end
  -- Capture the original content inset once. Resizing the slot scales it;
  -- item moves, texture swaps and transient icon inflation cannot enlarge it.
  local sx,sy=math.min(1,iw/width),math.min(1,ih/height)
  local x,y=0,0
  if icon.GetCenter and button.GetCenter then
   local ix,iy=icon:GetCenter();local bx,by=button:GetCenter()
   if ix and iy and bx and by then
    local bs=button.GetEffectiveScale and button:GetEffectiveScale()or 1
    local scale=icon.GetEffectiveScale and icon:GetEffectiveScale()or bs
    x=(ix*scale-bx*bs)/bs;y=(iy*scale-by*bs)/bs
   end
  end
  local mx,my=width*(1-sx)/2,height*(1-sy)/2
  r={icon=icon,anchor=button,sizeX=sx,sizeY=sy,
   positionX=math.max(-mx,math.min(mx,x))/width,positionY=math.max(-my,math.min(my,y))/height}
  records[button]=r
 end
 if not r.active or r.link~=link or r.quality~=quality or r.quest~=quest or r.width~=width or r.height~=height then
  r.drawWidth=width*r.sizeX;r.drawHeight=height*r.sizeY
  r.offsetX=width*r.positionX;r.offsetY=height*r.positionY
  E.PaintItemBorder(icon,button,quality,quest,r);E.SetItemBorderAlpha(icon,inventory and not quest and .85 or 1)
  r.active=true;r.link=link;r.quality=quality;r.quest=quest;r.width=width;r.height=height
 end
end
function Q.Container(frame)
 if not active or not frame or not frame.GetName or not frame:IsShown()then return end
 local name=frame:GetName();if not name then return end
 local bag=frame:GetID()
 if bag>4 and not bankOpen then return end
 for i=1,frame.size or 0 do
  local button=_G[name..'Item'..i]
  if visible(button)then
   local slot=button:GetID()
   paint(button,GetContainerItemLink(bag,slot),false,questInBag(bag,slot),true)
  end
 end
end
function Q.Bank(button)
 if not active or not visible(button)then return end
 if not bankOpen then hide(button);return end
 if button.isBag and button.GetInventorySlot then
  paint(button,GetInventoryItemLink('player',button:GetInventorySlot()))
 else
  local slot=button:GetID()
  paint(button,GetContainerItemLink(-1,slot),false,questInBag(-1,slot),true)
 end
end
function Q.Character(button)
 if active and visible(button)then paint(button,GetInventoryItemLink('player',button:GetID()))end
end
function Q.BagBar()
 if not active then return end
 for i=0,3 do Q.Character(_G['CharacterBag'..i..'Slot'])end
end
function Q.Flyout(button)
 if not active or not visible(button)then return end
 local location=button.location
 if type(location)~='number'or location<0 or location>=(PDFITEMFLYOUT_FIRST_SPECIAL_LOCATION or 4294967293)then hide(button);return end
 if not EquipmentManager_GetItemInfoByLocation then hide(button);return end
 local blocked=false
 if EquipmentManager_UnpackLocation then
  local _,bank,bags,slot,bag=EquipmentManager_UnpackLocation(location)
  if bank and not bankOpen then hide(button);return end
  if bags then blocked=questInBag(bag,slot)
  elseif bank then
   local first=BankButtonIDToInvSlotID and BankButtonIDToInvSlotID(1)or 40
   local nativeSlot=slot-first+1
   if nativeSlot>=1 and nativeSlot<=(NUM_BANKGENERIC_SLOTS or 28)then blocked=questInBag(-1,nativeSlot)end
  end
 end
 local id=EquipmentManager_GetItemInfoByLocation(location)
 paint(button,id,blocked)
end
function Q.ItemRackMenu(index,item)
 if not active then return end
 local button=_G['ItemRackMenu'..index];if not visible(button)then return end
 if not ItemRack or ItemRack.menuOpen==20 or item==0 or item=='MENU'or(ItemRackUser and ItemRackUser.Sets and ItemRackUser.Sets[item])then hide(button);return end
 local border=_G['ItemRackMenu'..index..'Border']
 local id=type(item)=='number'and item or type(item)=='string'and tonumber(item:match('^(%d+)'))
 paint(button,id,border and border:IsShown())
end
function Q.ItemRack()
 if not active or not ItemRack then return end
 for slot=0,19 do
  local button=_G['ItemRackButton'..slot]
  if visible(button)then local warning=_G['ItemRackButton'..slot..'Border'];paint(button,GetInventoryItemLink('player',slot),warning and warning:IsShown())end
 end
 if ItemRack.Menu then for i,item in ipairs(ItemRack.Menu)do Q.ItemRackMenu(i,item)end end
end
function Q.GearRackSets()
 if not active then return end
 local editor=ItemRackOpt
 if not editor or not editor.Inv or not ItemRackOptSubFrame2 then return end
 local shown=ItemRackOptSubFrame2:IsVisible()and E.ModuleEnabled('itemrack')
 for slot=0,19 do
  local widget='ItemRackOptInv'..slot
  local button=_G[widget]
  if visible(button)then
   local item=editor.Inv[slot]
   local id=shown and item and tonumber(tostring(item.id):match('^(%d+)'))
   local warning=_G[widget..'Border']
   paint(button,id and id>0 and id,warning and warning:IsShown())
  end
 end
end
local function installHooks()
 local function global(name,callback)
  local fn=_G[name]
  if type(fn)=='function'and hooks[name]~=fn then
   hooksecurefunc(name,callback);hooks[name]=_G[name]
  end
 end
 global('ContainerFrame_Update',Q.Container);global('ContainerFrame_OnShow',Q.Container)
 global('BankFrameItemButton_Update',Q.Bank);global('PaperDollItemSlotButton_Update',Q.Character)
 global('BagSlotButton_UpdateChecked',Q.Character)
 global('PaperDollFrameItemFlyout_DisplayButton',Q.Flyout)
 global('PaperDollFrameItemFlyout_OnShow',function()if active then Q.Refresh()end end)
 global('PaperDollFrameItemFlyout_DisplaySpecialButton',function(button)hide(button)end)
 if ItemRack then
  for _,name in ipairs({'BuildMenu','UpdateButtons','InitButtons','AddButton','ConstructLayout'})do
   local fn=ItemRack[name];local key='ItemRack.'..name
   if type(fn)=='function'and hooks[key]~=fn then hooksecurefunc(ItemRack,name,Q.ItemRack);hooks[key]=ItemRack[name]end
  end
  local name='CreateMenuButton';local key='ItemRack.'..name
  if type(ItemRack[name])=='function'and hooks[key]~=ItemRack[name]then hooksecurefunc(ItemRack,name,Q.ItemRackMenu);hooks[key]=ItemRack[name]end
 end
 if ItemRackOpt and type(ItemRackOpt.UpdateInv)=='function'and hooks.gearRackSets~=ItemRackOpt.UpdateInv then
  hooksecurefunc(ItemRackOpt,'UpdateInv',Q.GearRackSets);hooks.gearRackSets=ItemRackOpt.UpdateInv
 end
 for _,frame in ipairs({CharacterFrame or false,PaperDollFrame or false,BankFrame or false})do
  if frame and not shownHooks[frame]then shownHooks[frame]=true;frame:HookScript('OnShow',function()if active then Q.Refresh()end end)end
 end
end
local elapsed=0
local function updateSettings()
 if not ready then return end
 local s=E.Settings('bags')
 local wanted=s.enabled~=false and s.equipmentQualityBorders~=false
 excludeBagBar=s.excludeBagBarQualityBorders~=false
 if wanted==active then return end
 active=wanted
 for _,event in ipairs(inventoryEvents)do
  if active then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
 end
 if active then installHooks()
 else
  driver:SetScript('OnUpdate',nil);elapsed=0;Q.pending=false
  for button in pairs(records)do hide(button)end
 end
end
function Q.Refresh()
 updateSettings()
 if not active then return end
 Q.pending=false
 for i=1,NUM_CONTAINER_FRAMES or 13 do Q.Container(_G['ContainerFrame'..i])end
 if bankOpen then
  for i=1,NUM_BANKGENERIC_SLOTS or 28 do Q.Bank(_G['BankFrameItem'..i])end
  for i=1,NUM_BANKBAGSLOTS or 7 do Q.Bank(_G['BankFrameBag'..i..'Slot'])end
 end
 for _,slot in ipairs({'Head','Neck','Shoulder','Back','Chest','Shirt','Tabard','Wrist','Hands','Waist','Legs','Feet','Finger0','Finger1','Trinket0','Trinket1','MainHand','SecondaryHand','Ranged'})do Q.Character(_G['Character'..slot..'Slot'])end
 Q.BagBar()
 if PaperDollFrameItemFlyout and PaperDollFrameItemFlyout.buttons then
  for _,button in ipairs(PaperDollFrameItemFlyout.buttons)do Q.Flyout(button)end
 end
 Q.ItemRack();Q.GearRackSets()
end
local function flush(_,dt)
 elapsed=elapsed+dt
 if elapsed>=.03 then driver:SetScript('OnUpdate',nil);elapsed=0;Q.Refresh()end
end
local function schedule()driver:SetScript('OnUpdate',flush)end
-- Remember whether the bank is open even when quality borders are disabled.
for _,event in ipairs({'PLAYER_LOGIN','BANKFRAME_OPENED','BANKFRAME_CLOSED'})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='UNIT_INVENTORY_CHANGED'and unit~='player'then return end
 if event=='BANKFRAME_OPENED'then bankOpen=true elseif event=='BANKFRAME_CLOSED'then bankOpen=false end
 if event=='PLAYER_LOGIN'then ready=true;driver:UnregisterEvent(event);updateSettings()end
 if not active then return end
 if event=='ADDON_LOADED'then installHooks()end
 if event~='GET_ITEM_INFO_RECEIVED'or Q.pending then schedule()end
end)
end
