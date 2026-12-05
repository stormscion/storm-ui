local E=EpochModsStormscion
local schema=E.CPA.schemas.interface
if not schema or not GameTooltip or not GameTooltip.HookScript or not SetTooltipMoney or not MoneyFrame_Update then return end

local function enabled()
 return E.ModuleEnabled('tooltips')
end
local function bagSlot(owner)
 local name=owner and owner.GetName and owner:GetName()
 if not name then return end
 if name:match('^ContainerFrame%d+Item%d+$')then
  return owner:GetParent():GetID(),owner:GetID()
 end
 if name:match('^BankFrameItem%d+$')then return BANK_CONTAINER or -1,owner:GetID()end
end
local function stackSize(owner,link)
 local bag,slot=bagSlot(owner)
 if not bag then return end
 local slotLink=GetContainerItemLink(bag,slot)
 local item=link:match('item:[^|]+')
 if not item or not slotLink or slotLink:match('item:[^|]+')~=item then return end
 local _,count=GetContainerItemInfo(bag,slot)
 return count or 1
end

local price={}
local driver=CreateFrame('Frame')
local function sync(tooltip)
 if not price.name or tooltip:GetOwner()~=price.owner then return end
 local amount,prefix=price.amount,price.prefix
 if enabled()then
  local _,link=tooltip:GetItem()
  local count=link and stackSize(price.owner,link)
  if count then
   local unit=select(11,GetItemInfo(link))
   if type(unit)=='number'and unit>0 then
    amount=unit
    if count>1 and E.Settings('interface').tooltipVendor~=false and IsShiftKeyDown and IsShiftKeyDown()then
     amount,prefix=unit*count,SELL_PRICE..' x'..count..':'
    end
   end
  end
 end
 if amount==price.displayed and prefix==price.label then return end
 price.displayed,price.label=amount,prefix
 _G[price.name..'PrefixText']:SetText(prefix)
 MoneyFrame_Update(price.name,amount)
 local width=_G[price.name]:GetWidth()
 local minimum=tooltip:GetMinimumWidth()
 if price.extendedWidth and minimum==price.extendedWidth then minimum=price.originalWidth end
 local wanted=math.max(minimum,width)
 if wanted~=tooltip:GetMinimumWidth()then tooltip:SetMinimumWidth(wanted)end
 price.extendedWidth=wanted>minimum and wanted or nil
 price.originalWidth=minimum
end
local function clear()
 if not price.name then return end
 price.name=nil
 driver:UnregisterEvent('MODIFIER_STATE_CHANGED')
end

-- Watch the stock money widget after the client populates it. Updating the
-- existing coins keeps the row in the same tooltip rebuild and avoids a flash.
hooksecurefunc('SetTooltipMoney',function(tooltip,amount,_,prefix)
 if tooltip~=GameTooltip or not SELL_PRICE or (prefix~=SELL_PRICE and prefix~=SELL_PRICE..':')or not enabled()then return end
 local owner=tooltip:GetOwner()
 if not bagSlot(owner)or not tooltip.shownMoneyFrames then return end
 local name=tooltip:GetName()..'MoneyFrame'..tooltip.shownMoneyFrames
 if not _G[name]or not _G[name..'PrefixText']then return end
 price.name,price.owner,price.amount,price.prefix=name,owner,amount,prefix
 price.displayed,price.label,price.extendedWidth=amount,prefix,nil
 price.originalWidth=tooltip:GetMinimumWidth()
 driver:RegisterEvent('MODIFIER_STATE_CHANGED')
 sync(tooltip)
end)
GameTooltip:HookScript('OnHide',clear)
GameTooltip:HookScript('OnTooltipCleared',clear)
GameTooltip:HookScript('OnTooltipSetItem',sync)
driver:SetScript('OnEvent',function(_,_,key)
 if (key=='LSHIFT'or key=='RSHIFT')and GameTooltip:IsShown()then sync(GameTooltip)end
end)
local I=E.Interface
if I and I.RegisterSurfaceApply then I.RegisterSurfaceApply('tooltips',function()
 if price.name then sync(GameTooltip);if not enabled()then clear()end end
end)end
schema.sections[#schema.sections+1]={id='tooltipVendor',title='Item tooltip prices',fields={
 {key='tooltipVendor',type='toggle',label='Show stack sell price on Shift',default=true,
  tooltip='Hold Shift over a bag or bank stack to show its total in the native Sell Price row.'},
}}
