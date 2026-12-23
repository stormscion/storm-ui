local E=EpochModsStormscion
local B,C=E.Bags,E.CPA
if not B or not C or not C.schemas.bags then return end

local D={};B.DestroyItems=D
local LAST=NUM_BAG_SLOTS or 4
local DEFAULT_CAP=10
local MAX_SILVER=99999
local destroyOnlyMark='destroyOnly'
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
local function isDestroyMark(mark)
 return mark==true or mark==destroyOnlyMark
end
local function destroyMark(id)
 local mark=B.JunkMarks()[id]
 if isDestroyMark(mark)then return mark end
end
function B.IsMarkedDestroyJunk(id)
 return destroyMark(id)~=nil
end
function D.HasVendorMarks()
 local marks=B.JunkMarks()
 if not GetContainerItemQuestInfo or type(marks)~='table'then return false end
 for _,mark in pairs(marks)do if mark==true then return true end end
 return false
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
 local marks=B.JunkMarks()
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
local function questSlot(bag,slot,id)
 if B.IsVendorQuestSlot then return B.IsVendorQuestSlot(bag,slot,id)end
 local quest,questID,active=GetContainerItemQuestInfo(bag,slot)
 return flagged(quest)or flagged(questID)or flagged(active)
end
local conjuredTooltip
local function isConjuredConsumable(bag,slot,class,classID)
 local consumable=classID==0 or classID==nil and (class=='Consumable'or class==select(6,GetItemInfo(117)))
 if not consumable or not ITEM_CONJURED then return false end
 if not conjuredTooltip then
  conjuredTooltip=CreateFrame('GameTooltip','StormUIDestroyConjuredScanner',UIParent,'GameTooltipTemplate')
 end
 conjuredTooltip:SetOwner(UIParent,'ANCHOR_NONE');conjuredTooltip:ClearLines();conjuredTooltip:SetBagItem(bag,slot)
 local found=false
 for i=2,conjuredTooltip:NumLines()do
  local line=_G['StormUIDestroyConjuredScannerTextLeft'..i]
  if line and line:GetText()==ITEM_CONJURED then found=true;break end
 end
 conjuredTooltip:Hide()
 return found
end
local function itemValue(id,link,count,rule,marking,bag,slot)
 if rule.marks[id]=='saleOnly'then return end
 local vendor=rule.marks[id]=='vendor'
 if rule.keep[id]or vendor and rule.selling then return end
 local savedMark=rule.marks and rule.marks[id]
 local marked=vendor and 'vendor'or isDestroyMark(savedMark)and savedMark or marking or false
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
 -- Zero is a confirmed absence of vendor value. Only explicit destruction
 -- marks may use it, with a narrow use-spell exception for conjured consumables.
 local canDestroyWithoutValue=price==0 and marked and marked~='vendor'and not rule.selling
 if marked or quality==0 then
  if GetItemFamily and (GetItemFamily(link)or 0)~=0 then return end
  if GetItemSpell and GetItemSpell(link)and not (canDestroyWithoutValue and isConjuredConsumable(bag,slot,class,classID))then return end
 end
 if type(price)~='number'then return nil,'pending' end
 if price<=0 and not canDestroyWithoutValue then return end
 local value=price*count
 if not marking and value>rule.cap then return nil,'over' end
 return value,quality,marked
end
local function eligible(bag,slot,rule,marking)
 local texture,count,locked,quality,readable,lootable,link=GetContainerItemInfo(bag,slot)
 if not texture or flagged(locked)or flagged(lootable)or type(count)~='number'or count<1 then return end
 local allowsWhite=rule.verifiedWhite or marking or rule.includeMarked
 if type(quality)=='number'and quality>(allowsWhite and 1 or 0)then return end
 if not itemKey(link)then link=GetContainerItemLink(bag,slot)end
 local key=itemKey(link)
 if not key then return nil,'pending' end
 local id=tonumber(key:match('^item:(%d+)'))
 if not id then return end
 if questSlot(bag,slot,id)then return end
 local value,rarity,marked=itemValue(id,link,count,rule,marking,bag,slot)
 if not value then return nil,rarity end
 if marked and flagged(readable)then return end
 return {bag=bag,slot=slot,key=key,id=id,count=count,link=link,value=value,quality=rarity,texture=texture,marked=marked}
end
-- Build one rules snapshot per bag layout. The actual delete still rechecks
-- every slot, including its link, stack size, value and quest flags.
function D.AutomaticRules()
 local config=settings()
 local limit=silver(config.cap or DEFAULT_CAP)
 if not GetContainerItemQuestInfo then return end
 local rule=rules(config,limit or 0,true)
 rule.automatic=limit~=nil
 rule.vendor=D.VendorRules()
 return rule
end
-- Selling preserves the stack's value, so only destruction needs the price cap.
-- Revalidate the live slot with the same protections used when marking it.
function D.VendorRules(saleConfig)
 if not D.HasVendorMarks()then return end
 local config,profile=settings()
 local rule=rules(config,MAX_SILVER,true)
 saleConfig=saleConfig or profile.vendorSell or {}
 for id in tostring(saleConfig.smartKeep or ''):gmatch('%d+')do rule.keep[tonumber(id)]=true end
 rule.selling=true
 return rule
end
function D.VendorPrice(rule,bag,slot,link,count)
 local stack,reason=eligible(bag,slot,rule,true)
 if stack and stack.value>0 and rule.marks[stack.id]==true and destroyMark(stack.id)==true
  and stack.link==link and stack.count==count then
  return stack.value/count
 end
 return nil,reason
end
function D.AutomaticCategory(rule,bag,slot,id,quality,link,count)
 if not rule then return end
 local mark=rule.marks[id]
 if B.IsSaleMark(mark)then
  if B.MarkedVendorPrice(bag,slot,link,count)then return 'junk'end
 elseif mark==true and rule.vendor then
  if D.VendorPrice(rule.vendor,bag,slot,link,count)then return 'junk'end
 elseif mark==destroyOnlyMark then
  if eligible(bag,slot,rule,true)then return 'review'end
 elseif not mark and rule.automatic and (quality==0 or quality==1 and rule.verifiedWhite)then
  if eligible(bag,slot,rule)then return 'junk'end
 end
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
  and not questSlot(stack.bag,stack.slot,stack.id)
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
 local value,quality=itemValue(stack.id,stack.link,stack.count,rule,nil,stack.bag,stack.slot)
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
-- The visible list is the exact batch revalidated by the Destroy button.
function D.ReviewStacks(config,limit)
 return collect(rules(config,limit,true))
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
 if stack.marked=='vendor'then GameTooltip:AddLine('Marked junk. Sell at a merchant or destroy here.',1,.82,.28)
 elseif stack.marked then GameTooltip:AddLine('Manually marked for destruction',1,.82,.28)end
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
  stacks,total,pending,over=D.ReviewStacks(config,limit)
  preview=stacks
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
  local tag=(stack.marked==destroyOnlyMark or stack.value==0)and 'Destroy only'
   or stack.marked and 'Marked'
  local value=stack.value==0 and 'No vendor value'or money(stack.value)
  row.price:SetText((tag and '|cffffd146'..tag..'|r  'or'')..value);row:Show()
  if changed and GameTooltip and GameTooltip:GetOwner()==row then showItemTooltip(row)end
 end
 for i=#stacks+1,#rows do rows[i].stack=nil;rows[i]:Hide()end
 dialog.list:SetHeight(math.max(1,#stacks*24))
 if resetScroll then dialog.scroll:SetVerticalScroll(0)end
 if #stacks>0 then dialog.scroll:Show()else dialog.scroll:Hide()end
 dialog.confirm:SetText(('Destroy (%d)'):format(preview and #preview or 0))
 if preview and #preview>0 then dialog.confirm:Enable()else dialog.confirm:Disable()end
end
function D.CanMarkUnsellable(bag,slot)
 local stack=eligible(bag,slot,rules(settings(),MAX_SILVER,true),true)
 return stack and stack.value==0
end
function D.RefreshMarks()
 if dialog and dialog:IsShown()then refresh()end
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
 if destroyed<#selected then result=result..' Open Destroy / Sell Junk to review what remains.' end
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
 local title=text(f,14,'Destroy / Sell Junk');title:SetPoint('TOPLEFT',17,-15);title:SetTextColor(1,.82,.28)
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
 local config=settings()
 local limit=silver(config.cap or DEFAULT_CAP)
 if not limit then E.Print('Set a valid stack value limit in Bags settings.');return end
 local rule=rules(config,limit,true)
 local stacks,_,pending,over=collect(rule)
 if #stacks==0 then
  if pending then E.Print('Waiting for item information. Try again in a moment.')
  elseif over>0 then E.Print(('No matching stacks under the %ds limit. Open Destroy / Sell Junk to review prices.'):format(rule.cap/100))
  else E.Print('No eligible junk. Open Destroy / Sell Junk to review marks and filters.')end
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
  GameTooltip:SetText('Destroy / Sell Junk')
  GameTooltip:AddLine('Alt-right-click an item to mark or unmark junk. Auto-sell prioritizes sellable marks.',1,1,1,true)
  GameTooltip:AddLine('Left-click to review. Right-click this button to destroy all eligible junk within the limit, including marked items.',1,.82,.28,true)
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
  tooltip='The stack limit applies to all destruction, including marked junk. It does not limit vendor sales.'},
}
for _,category in ipairs(categories)do
 fields[#fields+1]={key='destroy.'..category.key,type='toggle',label=category.label,default=category.default,tooltip=category.tooltip}
end
table.insert(C.schemas.bags.sections,{id='destroy',title='Destroy items',fields=fields})
local prior=B.ApplySettings
B.ApplySettings=function(...)local a,b=prior(...);install();return a,b end
