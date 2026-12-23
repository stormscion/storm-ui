-- Shared allowlist for safe white vendor junk.
do
local B=EpochModsStormscion.Bags
-- Trophy groupers and lobsters checked against Wrath and Epoch quest
-- requirements and spell reagents. Other common items need positive evidence.
local verified={
 [13876]=true,[13877]=true,[13878]=true,[13879]=true,[13880]=true,
 [13907]=true,[13908]=true,[13909]=true,[13910]=true,[13911]=true,[13912]=true,[13913]=true,
}
local referenceIDs={3300,7073}
local function isJunk(class,subclass,classID,subclassID,reference)
 if type(classID)=='number'and type(subclassID)=='number'then return classID==15 and subclassID==0 end
 if reference.class==nil then
  reference.class=false
  for _,id in ipairs(referenceIDs)do
   local _,_,quality,_,_,kind,subtype=GetItemInfo(id)
   if quality==0 and kind and subtype and subtype~=''then
    reference.class,reference.subclass=kind,subtype
    break
   end
  end
 end
 if not reference.class or not subclass or subclass==''then return nil end
 return class==reference.class and subclass==reference.subclass
end
function B.VerifiedWhiteVendorPrice(id,link,reference)
 if not verified[id]or not GetItemSpell or not GetItemFamily then return end
 local name,_,quality,_,_,class,subclass,_,equipSlot,_,price,classID,subclassID=GetItemInfo(link)
 if not name or not class or type(quality)~='number'or type(price)~='number'then return nil,'pending' end
 if quality~=1 or equipSlot~=''or price<=0 then return end
 local junk=isJunk(class,subclass,classID,subclassID,reference)
 if junk==nil then return nil,'pending' end
 if not junk or GetItemSpell(link)or (GetItemFamily(link)or 0)~=0 then return end
 local stats=GetItemStats and GetItemStats(link)
 if stats and next(stats)then return end
 return price
end

-- Preserve sale eligibility when consolidating the old mark lists.
function B.JunkMarks()
 local s=EpochModsStormscion.Settings('bags')
 local marks=s.junkMarks
 if type(marks)~='table'then marks={};s.junkMarks=marks end
 local vendor=s.vendorSell
 if vendor and type(vendor.markedJunk)=='table'then
  for id,mark in pairs(vendor.markedJunk)do if mark==true then marks[id]='vendor'end end
  vendor.markedJunk=nil
 end
 local destroy=s.destroy
 if destroy and type(destroy.markedJunk)=='table'then
  for id,mark in pairs(destroy.markedJunk)do
   if not marks[id]and (mark==true or mark=='destroyOnly')then marks[id]=mark end
  end
  destroy.markedJunk=nil
 end
 return marks
end
function B.IsSaleMark(mark)return mark=='vendor'or mark=='saleOnly'end
function B.IsMarkedVendorJunk(id)return B.IsSaleMark(B.JunkMarks()[id])end
local function hasSaleMarks()
 for _,mark in pairs(B.JunkMarks())do if B.IsSaleMark(mark)then return true end end
end

local function questFlag(value)
 return value==true or type(value)=='number'and value>0
end

function B.IsVendorQuestSlot(bag,slot,id)
 if not GetContainerItemQuestInfo then return true end
 local quest,questID,active=GetContainerItemQuestInfo(bag,slot)
 local model=EpochModsStormscion.QuestModel
 return questFlag(quest)or questFlag(questID)or questFlag(active)
  or model and model.itemGoals and model.itemGoals[id]~=nil
end

function B.IsVendorQuestClass(class,classID,questClass)
 return classID==12 or class and (class=='Quest'or class==questClass or class==ITEM_CLASS_QUESTITEM or class==ITEM_CLASS_QUEST)
end

local function markedStack(bag,slot,marking)
 if not GetContainerItemQuestInfo then return end
 local texture,count,locked,_,readable,lootable,link=GetContainerItemInfo(bag,slot)
 if not texture or type(count)~='number'or count<1 or questFlag(readable)or questFlag(lootable)then return end
 link=link or GetContainerItemLink(bag,slot)
 local id=type(link)=='string'and tonumber(link:match('item:(%d+)'))
 if not id or id==6948 or B.IsVendorQuestSlot(bag,slot,id)then return end
 if questFlag(locked)then return nil,'pending'end
 local name,_,quality,_,_,class,_,_,equip,_,price,classID=GetItemInfo(link)
 if not name or not class or type(quality)~='number'or equip==nil or type(price)~='number'then return nil,'pending'end
 if (quality~=0 and quality~=1)or equip~=''or price<=0 then return end
 local questClass=not classID and select(6,GetItemInfo(2794))
 if B.IsVendorQuestClass(class,classID,questClass)then return end
 -- Food has a use spell. Herbs, ore and other materials may fit specialty
 -- bags. Authorize these only by explicit choice and never for destruction.
 local saleOnly=(GetItemSpell and GetItemSpell(link))or (GetItemFamily and (GetItemFamily(link)or 0)~=0)
 if saleOnly and (quality~=1 or not marking and B.JunkMarks()[id]~='saleOnly')then return end
 return {bag=bag,slot=slot,id=id,name=name,link=link,count=count,value=price*count,
  saleOnly=saleOnly,material=classID==7 or class=='Trade Goods'}
end

function B.MarkedVendorPrice(bag,slot,link,count)
 local stack,reason=markedStack(bag,slot)
 if stack and B.IsMarkedVendorJunk(stack.id)and stack.link==link and stack.count==count then
  return stack.value/count
 end
 return nil,reason
end

local E=EpochModsStormscion
local lastBag=NUM_BAG_SLOTS or 4
local function bagSlot(button)
 local parent=button and button.GetParent and button:GetParent()
 local bag=parent and parent.GetID and parent:GetID()
 if type(bag)=='number'and bag>=0 and bag<=lastBag then return bag,button:GetID()end
end
local button
local function updateMerchantButton()
 if not button then return end
 if MerchantFrame:IsShown()and MerchantFrame.selectedTab~=2 and E.ModuleEnabled('bags')and hasSaleMarks()then
  button:Show()
 else
  button:Hide()
 end
end

function B.JunkMarksChanged()
 updateMerchantButton()
 if B.DestroyItems then B.DestroyItems.RefreshMarks()end
 -- Explicit changes move a stack between categories. A merchant sale
 -- alone keeps the remaining stacks under the pointer.
 if B.Unified and B.Unified.RefreshCategories then B.Unified.RefreshCategories()end
end

local function markClick(item,mouse)
 if mouse~='RightButton'or not questFlag(IsAltKeyDown())or questFlag(IsShiftKeyDown())or questFlag(IsControlKeyDown())
  or not E.ModuleEnabled('bags')or GetCursorInfo()then return end
 if IsModifiedClick and (questFlag(IsModifiedClick('CHATLINK'))or questFlag(IsModifiedClick('DRESSUP'))
  or questFlag(IsModifiedClick('SOCKETITEM'))or questFlag(IsModifiedClick('SPLITSTACK')))then return end
 local bag,slot=bagSlot(item)
 if not bag then return end
 local link=GetContainerItemLink(bag,slot)
 local id=link and tonumber(link:match('item:(%d+)'))
 if not id then return end
 local marks=B.JunkMarks()
 if marks[id]then
  marks[id]=nil
  E.Print(link..' removed from marked junk.')
 else
  local stack,reason=markedStack(bag,slot,true)
  if stack then
   marks[id]=stack.saleOnly and 'saleOnly'or 'vendor'
   E.Print(link..(stack.saleOnly and ' marked for sale only.'or ' marked as junk for sale or manual destruction.')..(stack.material and ' Crafting material.'or''))
  elseif reason=='pending'then
   E.Print('Item information is unavailable or the slot is locked. Try again shortly.');return
  elseif B.DestroyItems and B.DestroyItems.CanMarkUnsellable(bag,slot)then
   marks[id]='destroyOnly'
   E.Print(link..' marked for destruction review. No vendor value.')
  else
   E.Print('Choose a sellable gray or white non-equipment item, or a conjured consumable. Quest items are protected.');return
  end
 end
 B.JunkMarksChanged()
 if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()==item and ContainerFrameItemButton_OnEnter then
  ContainerFrameItemButton_OnEnter(item)
 end
end

local function merchantReady()
 return E.ModuleEnabled('bags')and MerchantFrame:IsShown()and MerchantFrame.selectedTab~=2
  and not InCombatLockdown()and not GetCursorInfo()and not B.IsOrganizing()
  and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))and not (InRepairMode and questFlag(InRepairMode()))
  and not(B.QoL and B.QoL.IsMerchantBusy and B.QoL.IsMerchantBusy())
end
local function saleMatches(stack)
 local current=markedStack(stack.bag,stack.slot)
 return current and B.IsMarkedVendorJunk(current.id)and current.link==stack.link
  and current.count==stack.count and current.value==stack.value
end
local popup='STORM_UI_SELL_MARKED_JUNK'
local function sellMarked(_,stacks)
 if not merchantReady()then return end
 for _,stack in ipairs(stacks)do
  if not saleMatches(stack)then E.Print('Marked junk changed. Review the list again.');return end
 end
 for _,stack in ipairs(stacks)do
  if not merchantReady()or not saleMatches(stack)then break end
  UseContainerItem(stack.bag,stack.slot)
 end
end
local function reviewMarked()
 if not merchantReady()then E.Print('Wait for the current merchant action to finish.');return end
 local stacks,lines,total={},{},0
 local marked=B.JunkMarks()
 for bag=0,lastBag do
  for slot=1,GetContainerNumSlots(bag)do
   local link=GetContainerItemLink(bag,slot)
   local id=link and tonumber(link:match('item:(%d+)'))
   local stack=B.IsSaleMark(marked[id])and markedStack(bag,slot)
   if stack then
    total=total+stack.value;stacks[#stacks+1]=stack
    if #lines<6 then
     lines[#lines+1]=('%d × %s%s'):format(stack.count,stack.name,stack.material and ' (material)'or'')
    end
   end
  end
 end
 if #stacks==0 then E.Print('No marked junk can be sold.');return end
 if #stacks>#lines then lines[#lines+1]=('… and %d more stacks'):format(#stacks-#lines)end
 StaticPopup_Show(popup,GetCoinTextureString and GetCoinTextureString(total)or (total..' copper'),table.concat(lines,'\n'),stacks)
end

-- The stock click path calls protected item actions. Observe only alternate
-- clicks dispatched by FrameXML so normal uses remain in the native path.
if ContainerFrameItemButton_OnModifiedClick and hooksecurefunc then
 hooksecurefunc('ContainerFrameItemButton_OnModifiedClick',markClick)
end
if ContainerFrameItemButton_OnEnter and hooksecurefunc then
 hooksecurefunc('ContainerFrameItemButton_OnEnter',function(item)
  if not E.ModuleEnabled('bags')then return end
  local bag,slot=bagSlot(item)
  local link=bag and GetContainerItemLink(bag,slot)
  local mark=link and B.JunkMarks()[tonumber(link:match('item:(%d+)'))]
  if mark then
   local hint=mark=='destroyOnly'and 'Marked for destruction.'or mark=='saleOnly'and 'Marked for sale only.'or 'Marked as junk for sale or manual destruction.'
   GameTooltip:AddLine(hint..' Alt-right-click to remove.',1,.82,.28,true)
   GameTooltip:Show()
  end
 end)
end
if MerchantFrame and MerchantFrame.HookScript and StaticPopupDialogs and StaticPopup_Show then
 StaticPopupDialogs[popup]={text='Sell marked junk for %s?\n\n%s',button1=SELL or'Sell',button2=CANCEL or'Cancel',
  OnAccept=sellMarked,timeout=0,hideOnEscape=true}
 button=E.CreateToolbarButton(MerchantFrame,'junk','Review junk',104,22)
 if MerchantFrameCloseButton then
  button:SetPoint('TOPRIGHT',MerchantFrameCloseButton,'BOTTOMRIGHT',-12,-5)
 else
  button:SetPoint('TOPRIGHT',MerchantFrame,'TOPRIGHT',-42,-45)
 end
 button:SetScript('OnClick',reviewMarked)
 button:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_BOTTOMRIGHT')
  GameTooltip:SetText('Review marked junk')
  GameTooltip:AddLine('Review marked items and their vendor value before selling.',1,1,1,true)
  GameTooltip:Show()
 end)
 button:SetScript('OnLeave',function()GameTooltip:Hide()end)
 button:SetScript('OnHide',function(self)if GameTooltip:GetOwner()==self then GameTooltip:Hide()end end)
 button:Hide()
 MerchantFrame:HookScript('OnShow',updateMerchantButton)
 if MerchantFrame_Update and hooksecurefunc then hooksecurefunc('MerchantFrame_Update',updateMerchantButton)end
 MerchantFrame:HookScript('OnHide',function()if StaticPopup_Hide then StaticPopup_Hide(popup)end end)
end
end
