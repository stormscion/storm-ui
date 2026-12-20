local E=EpochModsStormscion
local B,C=E.Bags,E.CPA
if not B or not C or not C.schemas.bags then return end

local D={};B.DestroyItems=D
local LAST=NUM_BAG_SLOTS or 4
local DEFAULT_CAP=10
local MAX_SILVER=99999
local categories={
 {key='grayJunk',label='Gray junk',default=true,tooltip='Include poor-quality items without an equipment slot.'},
 {key='grayGear',label='Gray gear',default=true,tooltip='Include poor-quality equipment.'},
 {key='verifiedWhite',label='Verified white junk',default=false,tooltip='Include common items on the verified vendor-junk list.'},
}
local dialog,preview,pickup,held
local busyFrames={'BankFrame','GuildBankFrame','MerchantFrame','TradeFrame','MailFrame','AuctionFrame','LootFrame','StackSplitFrame','ItemSocketingFrame'}
local previewEvents={'BAG_UPDATE','ITEM_LOCK_CHANGED','GET_ITEM_INFO_RECEIVED','CURSOR_UPDATE',
 'PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED'}

local function silver(value)
 local n=tonumber(value)
 if n and n>=0 and n<=MAX_SILVER and n==math.floor(n)then return n end
end
local function settings()
 local s=E.Settings('bags')
 return type(s.destroy)=='table'and s.destroy or {},s
end
function B.IsMarkedDestroyJunk(id)
 local marks=settings().markedJunk
 return type(marks)=='table'and marks[id]==true
end
function D.HasVendorMarks()
 local marks=settings().markedJunk
 return GetContainerItemQuestInfo and type(marks)=='table'and next(marks)~=nil
end
local function categoryEnabled(config,category)
 local value=config[category.key]
 if value==nil then return category.default end
 return value==true
end
local function available()
 if not E.ModuleEnabled('bags')or InCombatLockdown()or UnitIsDeadOrGhost('player')or B.IsOrganizing()
  or not GetContainerItemQuestInfo or not DeleteCursorItem then return false end
 for _,name in ipairs(busyFrames)do
  local frame=_G[name]
  if frame and frame:IsShown()then return false end
 end
 return true
end
local function rules(config,limit,includeMarked)
 local _,s=settings()
 local keep={[6948]=true}
 local excluded=s.vendorSell and s.vendorSell.exclude
 if type(excluded)=='string'then
  for id in excluded:gmatch('%d+')do keep[tonumber(id)]=true end
 end
 local _,_,_,_,_,questClass=GetItemInfo(2794)
 local marks=type(config.markedJunk)=='table'and next(config.markedJunk)and config.markedJunk or nil
 local rule={cap=limit*100,keep=keep,questClass=questClass,includeMarked=includeMarked,marks=marks}
 for _,category in ipairs(categories)do rule[category.key]=categoryEnabled(config,category)end
 return rule
end
local function itemKey(link)
 return type(link)=='string'and link:match('item:[^|]+')or nil
end
local function flagged(value)
 return value==true or (type(value)=='number'and value>0)
end
local function questSlot(bag,slot)
 local quest,questID,active=GetContainerItemQuestInfo(bag,slot)
 return flagged(quest)or flagged(questID)or flagged(active)
end
local function itemValue(id,link,count,rule,marking)
 if rule.keep[id]or B.IsMarkedVendorJunk and B.IsMarkedVendorJunk(id)then return end
 local marked=marking or rule.marks and rule.marks[id]==true or false
 if marked and not rule.includeMarked then return end
 local name,_,quality,_,_,class,_,_,equipSlot,_,price,classID=GetItemInfo(link)
 if not name or not class or type(quality)~='number'then return nil,'pending' end
 if classID==12 or class=='Quest'or class==rule.questClass or class==ITEM_CLASS_QUESTITEM or class==ITEM_CLASS_QUEST then return end
 if marked then
  if (quality~=0 and quality~=1)or equipSlot~=''or not (GetItemSpell and GetItemFamily)then return end
 elseif quality==1 then
  if not rule.verifiedWhite then return end
  local verified,reason=B.VerifiedWhiteVendorPrice(id,link,rule)
  if not verified then return nil,reason end
  price=verified
 elseif quality==0 then
  if equipSlot and equipSlot~=''then
   if not rule.grayGear then return end
  elseif not rule.grayJunk then return end
 else return end
 if (marked or quality==0)and ((GetItemSpell and GetItemSpell(link))or (GetItemFamily and (GetItemFamily(link)or 0)~=0))then return end
 if type(price)~='number'then return nil,'pending' end
 if price<=0 then return end
 local value=price*count
 if not marking and value>rule.cap then return nil,'over' end
 return value,quality,marked
end
local function eligible(bag,slot,rule,marking)
 local texture,count,locked,quality,readable,lootable,link=GetContainerItemInfo(bag,slot)
 if not texture or flagged(locked)or flagged(lootable)or type(count)~='number'or count<1 then return end
 local allowsWhite=rule.verifiedWhite or marking or (rule.includeMarked and rule.marks)
 if type(quality)=='number'and quality>(allowsWhite and 1 or 0)then return end
 if not itemKey(link)then link=GetContainerItemLink(bag,slot)end
 local key=itemKey(link)
 if not key then return nil,'pending' end
 local id=tonumber(key:match('^item:(%d+)'))
 if not id then return end
 if questSlot(bag,slot)then return end
 local value,rarity,marked=itemValue(id,link,count,rule,marking)
 if not value then return nil,rarity end
 if marked and flagged(readable)then return end
 return {bag=bag,slot=slot,key=key,id=id,count=count,link=link,value=value,quality=rarity,texture=texture,marked=marked}
end
-- Build one rules snapshot per bag layout. The actual delete still rechecks
-- every slot, including its link, stack size, value and quest flags.
function D.AutomaticRules()
 local config=settings()
 local limit=silver(config.cap or DEFAULT_CAP)
 if limit and GetContainerItemQuestInfo then return rules(config,limit)end
end
function D.AutomaticCategory(rule,bag,slot,id,quality)
 if not rule then return end
 if rule.marks and rule.marks[id]then return 'review'end
 if quality~=0 and not (quality==1 and rule.verifiedWhite)then return end
 if eligible(bag,slot,rule)then return 'junk'end
end
-- Selling preserves the stack's value, so only destruction needs the price cap.
-- Revalidate the live slot with the same protections used when marking it.
function D.VendorRules()
 if D.HasVendorMarks()then return rules(settings(),MAX_SILVER,true)end
end
function D.VendorPrice(rule,bag,slot,link,count)
 local stack,reason=eligible(bag,slot,rule,true)
 if stack and rule.marks[stack.id]==true and stack.link==link and stack.count==count then
  return stack.value/count
 end
 return nil,reason
end
local function sameStack(a,b)
 return a and b and a.bag==b.bag and a.slot==b.slot and a.key==b.key
  and a.count==b.count and a.value==b.value and a.quality==b.quality and a.marked==b.marked
end
local function onCursor(stack)
 local kind,id,link=GetCursorInfo()
 return kind=='item'and id==stack.id and itemKey(link)==stack.key
end
local function sourceMatches(stack)
 local texture,count,locked,_,_,_,link=GetContainerItemInfo(stack.bag,stack.slot)
 return not texture or (flagged(locked)and count==stack.count
  and not questSlot(stack.bag,stack.slot)
  and itemKey(link or GetContainerItemLink(stack.bag,stack.slot))==stack.key)
end

-- Capture the full stack before the native button picks it up. A split or
-- different cursor operation invalidates this record, even for the same item.
local function clearTracked()pickup=nil;held=nil end
local function mouseDown(button,click)
 clearTracked()
 local config=settings()
 if click~='LeftButton'or config.skipConfirm~=true or not available()or GetCursorInfo()then return end
 local bag,slot=button:GetParent():GetID(),button:GetID()
 if bag<0 or bag>LAST then return end
 pickup=eligible(bag,slot,rules(config,silver(config.cap)or DEFAULT_CAP))
 if pickup then pickup.time=GetTime()end
end
local function pickedUp(bag,slot)
 local stack=pickup
 clearTracked()
 if stack and stack.bag==bag and stack.slot==slot and GetTime()-stack.time<=2
  and onCursor(stack)and sourceMatches(stack)then held=stack end
end
local hooked=setmetatable({},{__mode='k'})
local function hookButtons(frame,size,id)
 if not frame or not size or not id or id<0 or id>LAST then return end
 local name=frame:GetName()
 if not name then return end
 for index=1,size do
  local button=_G[name..'Item'..index]
  if button and not hooked[button]then
   hooked[button]=true
   button:HookScript('OnMouseDown',mouseDown)
  end
 end
end
local function nativeConfirm(which)
 if which~='DELETE_ITEM'or not held then return end
 local stack=held;clearTracked()
 local config=settings()
 if not available()or config.skipConfirm~=true or GetTime()-stack.time>30
  or IsShiftKeyDown()or not onCursor(stack)or not sourceMatches(stack)then return end
 local rule=rules(config,silver(config.cap)or DEFAULT_CAP)
 local value,quality=itemValue(stack.id,stack.link,stack.count,rule)
 if value~=stack.value or quality~=stack.quality then return end
 local popup=StaticPopup_FindVisible(which)
 if popup and popup.button1 then popup.button1:Click()end
end
local installed
local function install()
 if installed or settings().skipConfirm~=true or not ContainerFrame_GenerateFrame or not StaticPopup_FindVisible then return end
 installed=true
 hooksecurefunc('ContainerFrame_GenerateFrame',hookButtons)
 hooksecurefunc('StaticPopup_Show',nativeConfirm)
 hooksecurefunc('PickupContainerItem',pickedUp)
 for _,name in ipairs({'SplitContainerItem','PickupInventoryItem','PickupGuildBankItem','SplitGuildBankItem',
  'PickupMerchantItem','PickupTradeItem','PickupTradePlayerItem','PickupMailItem','ClearCursor','DeleteCursorItem'})do
  if type(_G[name])=='function'then hooksecurefunc(name,clearTracked)end
 end
 for i=1,NUM_CONTAINER_FRAMES or 0 do
  local frame=_G['ContainerFrame'..i]
  if frame and frame:IsShown()then hookButtons(frame,frame.size,frame:GetID())end
 end
 local driver=CreateFrame('Frame')
 driver:RegisterEvent('CURSOR_UPDATE')
 driver:SetScript('OnEvent',function()if held and not onCursor(held)then held=nil end end)
end

local function money(value)
 return GetCoinTextureString and GetCoinTextureString(value,11)or tostring(value)..'c'
end
local function collect(rule)
 local stacks,total,pending,over={},0,false,0
 for bag=0,LAST do
  for slot=1,GetContainerNumSlots(bag)do
   local stack,reason=eligible(bag,slot,rule)
   if stack then stacks[#stacks+1]=stack;total=total+stack.value end
   if reason=='pending'then pending=true elseif reason=='over'then over=over+1 end
  end
 end
 table.sort(stacks,function(a,b)
  if a.value~=b.value then return a.value<b.value end
  if a.bag~=b.bag then return a.bag<b.bag end
  return a.slot<b.slot
 end)
 return stacks,total,pending,over
end
local updatePreview,destroyRow
local function schedulePreview(delay)
 local at=GetTime()+delay
 dialog.refreshAt=math.min(dialog.refreshAt or at,at)
 dialog:SetScript('OnUpdate',updatePreview)
end
local function showItemTooltip(row)
 local stack=row.stack
 if not stack or not GameTooltip then return end
 GameTooltip:SetOwner(row,'ANCHOR_RIGHT')
 GameTooltip:SetHyperlink(stack.link)
 if stack.marked then GameTooltip:AddLine('Manually marked for destruction',1,.82,.28)end
 GameTooltip:AddLine('Right-click to destroy this stack',.65,.78,.95)
 GameTooltip:Show()
end
local function hideItemTooltip(row)
 if GameTooltip and GameTooltip:GetOwner()==row then GameTooltip:Hide()end
end
local function makeRow(parent,index)
 local row=CreateFrame('Button',nil,parent)
 row:SetPoint('TOPLEFT',parent,'TOPLEFT',0,-(index-1)*24)
 row:SetPoint('TOPRIGHT',parent,'TOPRIGHT',0,-(index-1)*24)
 row:SetHeight(24)
 row:SetHighlightTexture([[Interface\Buttons\WHITE8X8]],'BLEND')
 row:GetHighlightTexture():SetVertexColor(.55,.73,.92,.16)
 row.icon=row:CreateTexture(nil,'ARTWORK')
 row.icon:SetPoint('LEFT',3,0);row.icon:SetSize(18,18);row.icon:SetTexCoord(.07,.93,.07,.93)
 row.price=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 C.Font(row.price,10,'');row.price:SetPoint('RIGHT',-3,0)
 row.name=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 C.Font(row.name,11,'');row.name:SetJustifyH('LEFT')
 row.name:SetPoint('LEFT',row.icon,'RIGHT',7,0);row.name:SetPoint('RIGHT',row.price,'LEFT',-8,0)
 if row.name.SetWordWrap then row.name:SetWordWrap(false)end
 row:RegisterForClicks('RightButtonUp')
 row:SetScript('OnEnter',showItemTooltip)
 row:SetScript('OnLeave',hideItemTooltip)
 row:SetScript('OnHide',function(self)self.pressed=nil;hideItemTooltip(self)end)
 row:SetScript('OnMouseDown',function(self,button)
  self.pressed=button=='RightButton'and self.stack or nil
 end)
 row:SetScript('OnClick',function(self,button)
  local stack=self.pressed;self.pressed=nil
  if button=='RightButton'and stack then destroyRow(self,stack)end
 end)
 return row
end
local function refresh(resetScroll)
 local config=settings()
 local limit=silver(dialog.cap:GetText())
 preview=nil
 local total,stacks,pending,over=0,{},false,0
 if limit and available()and not GetCursorInfo()then
  stacks,total,pending,over=collect(rules(config,limit,true));preview=stacks
 end
 local message
 if not limit then message='Enter a value in silver.'
 elseif not preview then message='Finish the current bag action.'
 elseif #stacks>0 then message=('%d %s worth %s total'):format(#stacks,#stacks==1 and 'stack' or 'stacks',money(total))
 elseif pending and GetTime()<(dialog.retryUntil or 0)then message='Waiting for item data…'
 elseif over>0 then message='No eligible stacks at this limit.'
 else message='No eligible stacks.'end
 dialog.summary:SetText(message)
 for _,category in ipairs(categories)do dialog.filters[category.key]:SetChecked(categoryEnabled(config,category))end
 dialog.waiting=pending
 if pending and GetTime()<(dialog.retryUntil or 0)then schedulePreview(.35)end
 local rows=dialog.rows
 for i,stack in ipairs(stacks)do
  local row=rows[i]or makeRow(dialog.list,i);rows[i]=row
  local changed=not sameStack(row.stack,stack)
  row.stack=stack
  row.icon:SetTexture(stack.texture)
  row.name:SetText(('%d × %s'):format(stack.count,stack.link))
  row.price:SetText((stack.marked and '|cffffd146Marked|r  'or'')..money(stack.value));row:Show()
  if changed and GameTooltip and GameTooltip:GetOwner()==row then showItemTooltip(row)end
 end
 for i=#stacks+1,#rows do rows[i].stack=nil;rows[i]:Hide()end
 dialog.list:SetHeight(math.max(1,#stacks*24))
 if resetScroll then dialog.scroll:SetVerticalScroll(0)end
 if #stacks>0 then dialog.scroll:Show();dialog.confirm:Enable()
 else dialog.scroll:Hide();dialog.confirm:Disable()end
end
local function carriedSlot(button)
 local parent=button and button:GetParent()
 local bag=parent and parent:GetID()
 if type(bag)=='number'and bag>=0 and bag<=LAST then return bag,button:GetID()end
end
local function markClick(button,click)
 if click~='RightButton'or not flagged(IsControlKeyDown())or flagged(IsAltKeyDown())or flagged(IsShiftKeyDown())
  or not E.ModuleEnabled('bags')or GetCursorInfo()or not GetContainerItemQuestInfo then return end
 if IsModifiedClick and (flagged(IsModifiedClick('CHATLINK'))or flagged(IsModifiedClick('SOCKETITEM'))
  or flagged(IsModifiedClick('SPLITSTACK')))then return end
 local bag,slot=carriedSlot(button)
 if not bag then return end
 local link=GetContainerItemLink(bag,slot)
 local id=link and tonumber(link:match('item:(%d+)'))
 if not id then return end
 local config,s=settings()
 local marks=type(config.markedJunk)=='table'and config.markedJunk
 if marks and marks[id]then
  marks[id]=nil
  E.Print(link..' removed from marked destruction.')
 else
  if B.IsMarkedVendorJunk and B.IsMarkedVendorJunk(id)then
   E.Print('Alt-right-click to remove the vendor junk mark first.')
   return
  end
  if not eligible(bag,slot,rules(config,MAX_SILVER,true),true)then
   E.Print('Choose a gray or white item with a vendor price and no quest flag, equipment slot, or use.')
   return
  end
  marks=marks or{};config.markedJunk=marks;s.destroy=config;marks[id]=true
  E.Print(link..' marked for destruction. Auto-sells first at merchants.')
 end
 if dialog and dialog:IsShown()then refresh()end
 if GameTooltip and GameTooltip:GetOwner()==button and ContainerFrameItemButton_OnEnter then
  ContainerFrameItemButton_OnEnter(button)
 end
end
if hooksecurefunc and ContainerFrameItemButton_OnModifiedClick then
 hooksecurefunc('ContainerFrameItemButton_OnModifiedClick',markClick)
end
if hooksecurefunc and ContainerFrameItemButton_OnEnter then
 hooksecurefunc('ContainerFrameItemButton_OnEnter',function(button)
  if not E.ModuleEnabled('bags')then return end
  local bag,slot=carriedSlot(button)
  local link=bag and GetContainerItemLink(bag,slot)
  if link and B.IsMarkedDestroyJunk(tonumber(link:match('item:(%d+)')))then
   GameTooltip:AddLine('Marked for destruction. Auto-sells first at merchants. Ctrl-right-click to remove.',1,.82,.28,true)
   GameTooltip:Show()
  end
 end)
end
updatePreview=function(self)
 if GetTime()<self.refreshAt then return end
 self.refreshAt=nil;self:SetScript('OnUpdate',nil)
 refresh()
end
local function saveCap(input)
 if not input.dirty then return end
 local limit=silver(input:GetText())
 if not limit then return end
 input.dirty=nil
 if silver(settings().cap)~=limit then C.Set('bags','destroy.cap',tostring(limit))end
end
local function refreshFromInput()
 dialog.retryUntil=GetTime()+5
 refresh(true)
end
local function applyCap()
 saveCap(dialog.cap)
 refreshFromInput()
end
local function destroyStack(stack)
 PickupContainerItem(stack.bag,stack.slot)
 if onCursor(stack)then
  if sourceMatches(stack)then
   DeleteCursorItem()
   if not GetCursorInfo()then return true end
  end
  -- If the client rejected the request, return only the item we picked up.
  if onCursor(stack)then ClearCursor()end
 end
 return false
end
destroyRow=function(row,stack)
 local limit=silver(dialog.cap:GetText())
 if not preview or not limit or not available()or GetCursorInfo()then refresh();return end
 if B.AutoSort then B.AutoSort.ManualInput(false)end
 local rule=rules(settings(),limit,true)
 if not sameStack(row.stack,stack)or not sameStack(stack,eligible(stack.bag,stack.slot,rule))then
  E.Print('That stack changed. Review the refreshed list.');refresh();return
 end
 if destroyStack(stack)then
  C.Set('bags','destroy.cap',tostring(limit))
  E.Print(('Destroyed %d × %s.'):format(stack.count,stack.link))
 else E.Print('The stack could not be destroyed.')end
 refresh()
end
local function run(selected,rule)
 local destroyed=0
 for _,stack in ipairs(selected)do
  if not available()or GetCursorInfo()or not sameStack(stack,eligible(stack.bag,stack.slot,rule))or not destroyStack(stack)then break end
  destroyed=destroyed+1
 end
 local result=('Destroyed %d of %d %s.'):format(destroyed,#selected,#selected==1 and 'stack' or 'stacks')
 if destroyed<#selected then result=result..' Open Destroy junk to review what remains.' end
 E.Print(result)
end
local function confirm()
 if not preview or #preview==0 or not available()or GetCursorInfo()then refresh();return end
 if B.AutoSort then B.AutoSort.ManualInput(false)end
 local config=settings()
 local limit=silver(dialog.cap:GetText())
 if not limit then refresh();return end
 local rule=rules(config,limit,true)
 local selected=preview
 -- Revalidate every displayed location before starting the destructive batch.
 for _,stack in ipairs(selected)do
  if not sameStack(stack,eligible(stack.bag,stack.slot,rule))then
   E.Print('Bags changed. Review the refreshed list before destroying items.');refresh();return
  end
 end
 C.Set('bags','destroy.cap',tostring(limit))
 dialog:Hide()
 run(selected,rule)
end
local function text(frame,size,value)
 local label=frame:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 C.Font(label,size,'');label:SetText(value);return label
end
local function build(owner)
 local f=CreateFrame('Frame','StormUIDestroyItems',owner)
 f:SetSize(364,316);f:SetPoint('CENTER',owner,'CENTER');f:SetFrameStrata('FULLSCREEN_DIALOG')
 f:EnableMouse(true);f:SetClampedToScreen(true);C.SetBagPanelAppearance(f,true)
 local title=text(f,14,'Destroy junk');title:SetPoint('TOPLEFT',17,-15);title:SetTextColor(1,.82,.28)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',-5,-4);close:SetScript('OnClick',function()f:Hide()end)
 local label=text(f,11,'Limit per stack');label:SetPoint('TOPLEFT',17,-47)
 local cap=CreateFrame('EditBox','StormUIDestroyItemsCap',f,'InputBoxTemplate');f.cap=cap
 cap:SetSize(61,22);cap:SetPoint('LEFT',label,'RIGHT',10,0)
 cap:SetNumeric(true);cap:SetMaxLetters(5);cap:SetAutoFocus(false)
 cap:SetScript('OnEnterPressed',function(self)self:ClearFocus();applyCap()end)
 cap:SetScript('OnEditFocusLost',saveCap)
 cap:SetScript('OnEscapePressed',function()f:Hide()end)
 local unit=text(f,11,'silver');unit:SetPoint('LEFT',cap,'RIGHT',7,0)
 f.filters={}
 for i,category in ipairs(categories)do
  local key=category.key
  local check=CreateFrame('CheckButton',nil,f,'UICheckButtonTemplate')
  check:SetSize(22,22);check:SetPoint('TOPLEFT',16+(i-1)*92,-71)
  local caption=text(f,11,category.label);caption:SetPoint('LEFT',check,'RIGHT',2,0)
  if check.SetHitRectInsets then check:SetHitRectInsets(0,-caption:GetStringWidth()-2,0,0)end
  check:SetScript('OnClick',function(self)
   C.Set('bags','destroy.'..key,not not self:GetChecked());refreshFromInput()
  end)
  f.filters[key]=check
 end
 local scroll=CreateFrame('ScrollFrame','StormUIDestroyItemsScroll',f,'UIPanelScrollFrameTemplate');f.scroll=scroll
 scroll:SetPoint('TOPLEFT',16,-98);scroll:SetPoint('BOTTOMRIGHT',-33,62)
 local list=CreateFrame('Frame',nil,scroll);list:SetSize(315,1);scroll:SetScrollChild(list);f.list=list;f.rows={}
 f.summary=text(f,11,'');f.summary:SetPoint('BOTTOMLEFT',17,46)
 local button=CreateFrame('Button',nil,f,'UIPanelButtonTemplate');f.confirm=button
 button:SetSize(125,23);button:SetPoint('BOTTOMRIGHT',-15,14);button:SetText('Destroy stacks')
 button:SetScript('OnClick',confirm)
 local refreshButton=CreateFrame('Button',nil,f,'UIPanelButtonTemplate')
 refreshButton:SetSize(72,23);refreshButton:SetPoint('BOTTOMLEFT',15,14);refreshButton:SetText('Refresh')
 refreshButton:SetScript('OnClick',applyCap)
 f:SetScript('OnEvent',function(self,event,bag)
  if (event=='GET_ITEM_INFO_RECEIVED'and not self.waiting)
   or ((event=='BAG_UPDATE'or event=='ITEM_LOCK_CHANGED')and type(bag)=='number'and (bag<0 or bag>LAST))then return end
  schedulePreview(.08)
 end)
 f:SetScript('OnHide',function(self)
  saveCap(cap);cap:ClearFocus();preview=nil
  for _,row in ipairs(self.rows)do row.stack=nil;row.pressed=nil;hideItemTooltip(row)end
  self:UnregisterAllEvents();self:SetScript('OnUpdate',nil)
  self.refreshAt=nil;self.waiting=nil
 end)
 f:Hide()
 C.RegisterEscapeWindow(f)
 return f
end
function D.ApplyBackgroundOpacity(opacity)
 if dialog and C.SetBagBackgroundOpacity then C.SetBagBackgroundOpacity(dialog,opacity)end
end
function D.Open(owner)
 if not available()or GetCursorInfo()then E.Print('Finish the current bag action before destroying items.');return end
 if B.AutoSort then B.AutoSort.ManualInput(false)end
 if not dialog then dialog=build(owner)end
 if B.BackgroundOpacity then D.ApplyBackgroundOpacity(B.BackgroundOpacity())end
 if dialog:GetParent()~=owner then
  dialog:Hide();dialog:SetParent(owner)
  dialog:ClearAllPoints();dialog:SetPoint('CENTER',owner,'CENTER')
 elseif dialog:IsShown()then dialog:Hide();return end
 local config=settings()
 dialog.cap:SetScript('OnTextChanged',nil)
 dialog.cap:SetText(tostring(silver(config.cap)or DEFAULT_CAP))
 dialog.cap.dirty=nil
 dialog.cap:SetScript('OnTextChanged',function(self)self.dirty=true;refreshFromInput()end)
 for _,event in ipairs(previewEvents)do dialog:RegisterEvent(event)end
 dialog:Show();refreshFromInput()
end
function D.Close(owner)
 if dialog and (not owner or dialog:GetParent()==owner)then dialog:Hide()end
end
function D.Run()
 if not available()or GetCursorInfo()then E.Print('Finish the current bag action before destroying items.');return end
 if B.AutoSort then B.AutoSort.ManualInput(false)end
 local rule=D.AutomaticRules()
 if not rule then E.Print('Set a valid stack value limit in Bags settings.');return end
 local stacks,_,pending,over=collect(rule)
 if #stacks==0 then
  if pending then E.Print('Waiting for item information. Try again in a moment.')
  elseif over>0 then E.Print(('No matching stacks under the %ds limit. Left-click Destroy junk to review prices.'):format(rule.cap/100))
  else E.Print('No automatic junk matches. Left-click Destroy junk to review marks and filters.')end
  return
 end
 D.Close()
 run(stacks,rule)
end

function D.SetButtonActions(button,owner)
 button:RegisterForClicks('LeftButtonUp','RightButtonUp')
 button:SetScript('OnClick',function(_,click)
  GameTooltip:Hide()
  if click=='RightButton'then D.Run()else D.Open(owner)end
 end)
 button:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  GameTooltip:SetText('Destroy junk')
  GameTooltip:AddLine('Left-click to review. Ctrl-right-click a bag item to mark its stacks for destruction and automatic sale at merchants.',1,1,1,true)
  GameTooltip:AddLine('Right-click to destroy matching automatic junk within the saved stack value limit.',1,1,1,true)
  GameTooltip:Show()
 end)
 button:SetScript('OnLeave',function()GameTooltip:Hide()end)
 button:SetScript('OnHide',function(self)if GameTooltip:GetOwner()==self then GameTooltip:Hide()end end)
end

function D.UpdateBackpackButton(frame,wanted)
 local button=frame.epochBagDestroy
 if wanted and not button then
  local name=frame:GetName()
  local title=_G[name..'Name']
  local organize=frame.epochBagOrganize
  if not title or not organize then return end
  button=E.CreateToolbarButton(frame,'junk')
  button:SetPoint('RIGHT',organize,'LEFT',-2,0)
  button.title=title
  frame.epochBagDestroy=button
  D.SetButtonActions(button,frame)
  frame:HookScript('OnHide',function()D.UpdateBackpackButton(frame,false)end)
 end
 if not button then return end
 local title=button.title
 if wanted then
  button:SetFrameLevel(frame:GetFrameLevel()+3)
  if InCombatLockdown()then button:Disable()else button:Enable()end
  button:Show()
  local left,limit=title:GetLeft(),button:GetLeft()
  if left and limit then
   local original=button.titleWidth or title:GetWidth()
   local width=math.max(1,math.min(original,limit-left-3))
   if width~=title:GetWidth()then
    button.titleWidth=original
    -- Keep the title on the stock header baseline above the search box.
    title:SetWidth(width)
   end
  end
 else
  if button.titleWidth then
   title:SetWidth(button.titleWidth)
   button.titleWidth=nil
  end
  button:Hide()
  D.Close(frame)
 end
end

local function validateCap(value)
 local limit=silver(value)
 if limit then return tostring(limit)end
 return nil,'Enter a whole number from 0 to '..MAX_SILVER..' silver.'
end
local fields={
 {key='destroy.skipConfirm',type='toggle',label='Skip confirmation for eligible items',default=false,
  tooltip='Applies when dropping an eligible bag stack into the world. Hold Shift to keep the confirmation.'},
 {key='destroy.cap',type='text',label='Stack value limit (silver)',default=tostring(DEFAULT_CAP),maxLetters=5,validate=validateCap,
  tooltip='Limits destruction only. Ctrl-right-click marks an item for review and automatic sale at merchants, even with general auto-sell off. Quest items, usable items, Hearthstones, and sale exceptions are protected.'},
}
for _,category in ipairs(categories)do
 fields[#fields+1]={key='destroy.'..category.key,type='toggle',label=category.label,default=category.default,tooltip=category.tooltip}
end
table.insert(C.schemas.bags.sections,{id='destroy',title='Destroy items',fields=fields})
local prior=B.ApplySettings
B.ApplySettings=function(...)local a,b=prior(...);install();return a,b end
