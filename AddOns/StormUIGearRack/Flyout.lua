local E=EpochModsStormscion
local R=E.GearRackRuntime
local panel,owner,fade,tooltipResizeHooked,placingTooltip
local buttons={}
local texture=[[Interface\Buttons\WHITE8X8]]
local quickslot=[[Interface\Buttons\UI-Quickslot2]]
local unequipIcon=[[Interface\Buttons\UI-GroupLoot-Pass-Up]]
local emptyRim=[[Interface\Buttons\UI-Quickslot]]
local setFlyoutGap=5
local slotButtons={}
R.SlotNames={[0]='Ammo','Head','Neck','Shoulder','Shirt','Chest','Waist','Legs','Feet','Wrist','Hands',
 'Ring 1','Ring 2','Trinket 1','Trinket 2','Cloak','Main hand','Off hand','Ranged','Tabard'}
local function place(frame,point,relative,parentPoint,x,y)
 frame:ClearAllPoints();frame:SetPoint(point,relative,parentPoint,x or 0,y or 0)
end
local function closeTooltip(button)
 if GameTooltip and GameTooltip:IsOwned(button)then GameTooltip:Hide()end
end
function R.CreateItemArt(button,inset)
 inset=inset or 2
 button:SetBackdrop({bgFile=texture,edgeFile=texture,edgeSize=1})
 button:SetBackdropColor(.08,.085,.095,1)
 button:SetBackdropBorderColor(.34,.36,.39,1)
 local icon=button:CreateTexture(nil,'ARTWORK')
 icon:SetPoint('TOPLEFT',button,'TOPLEFT',inset,-inset)
 icon:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',-inset,inset)
 icon:SetTexCoord(.075,.925,.075,.925)
 button.icon,button.itemArtInset=icon,inset
 button:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]],'ADD')
end
function R.PaintItemArt(button,iconPath,quality)
 local icon=button.icon
 icon:SetTexture(iconPath)
 local rarity=iconPath and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality] and quality or nil
 if button.artQuality==rarity then return end
 button.artQuality=rarity
 button:SetBackdropBorderColor(.34,.36,.39,rarity and 0 or 1)
 if rarity then
  local padding=2*button.itemArtInset
  E.PaintItemBorder(icon,button,rarity,false,{anchor=button,drawWidth=button:GetWidth()-padding,
   drawHeight=button:GetHeight()-padding,offsetX=0,offsetY=0})
  E.SetItemBorderAlpha(icon,1)
 else
  E.HideItemBorder(icon)
 end
end
function R.CloseFlyout()
 if panel then
  if panel:IsShown()then panel:Hide()end
  for _,button in ipairs(buttons)do closeTooltip(button);button.item=nil end
 end
 owner=nil
end
function R.FlyoutState(anchor)
 local shown=owner==anchor and panel and panel:IsShown()
 return shown,shown and panel:IsMouseOver()
end
local function stopFade()
 fade=nil
 panel:SetScript('OnUpdate',nil)
end
local function stepFade(self,elapsed)
 fade.elapsed=math.min(fade.duration,fade.elapsed+elapsed)
 local progress=fade.elapsed/fade.duration
 self:SetAlpha(fade.start+(fade.target-fade.start)*progress)
 if progress==1 then
  local hide=fade.hide
  stopFade()
  if hide then R.CloseFlyout()end
 end
end
local function fadeTo(target,duration,hide)
 if fade and fade.hide==hide and fade.target==target then return end
 local start=panel:GetAlpha()
 if start==target then
  stopFade()
  if hide then R.CloseFlyout()end
  return
 end
 fade={start=start,target=target,elapsed=0,duration=duration,hide=hide}
 panel:SetScript('OnUpdate',stepFade)
end
function R.DismissFlyout(anchor)
 if owner==anchor and panel:IsShown()then fadeTo(0,.10,true)end
end
function R.ResumeFlyout(anchor)
 if owner==anchor and fade and fade.hide then fadeTo(panel.openAlpha,.08,false)end
end

function R.IsSetFlyoutTooltip(button)
 return button and owner and panel.setEditor and panel:IsShown()
  and (button:GetParent()==panel or button.setEditorSlot and button:GetParent()==owner:GetParent())
end
function R.PlaceSetTooltip(button)
 if placingTooltip or not R.IsSetFlyoutTooltip(button)then return end
 local tip=GameTooltip
 local rect=E.FrameRectInUI
 local left,right,bottom,top
 local screenLeft,screenRight,screenBottom,screenTop
 local ownerLeft,ownerRight,ownerBottom,ownerTop
 if rect then
  left,right,bottom,top=rect(panel)
  screenLeft,screenRight,screenBottom,screenTop=rect(UIParent)
  ownerLeft,ownerRight,ownerBottom,ownerTop=rect(owner)
  if not left and ownerLeft and screenBottom and screenTop then
   local scale=panel:GetEffectiveScale()/UIParent:GetEffectiveScale()
   local width,height=panel:GetWidth()*scale,panel:GetHeight()*scale
   left=panel.openLeft and ownerLeft-setFlyoutGap-width or ownerRight+setFlyoutGap
   right=left+width
   top=math.max(screenBottom+height,math.min(ownerTop,screenTop))
   bottom=top-height
  end
 end
 local preferRight=button.setEditorSlot and panel.openLeft or not button.setEditorSlot and not panel.openLeft
 if not(left and right and bottom and top and screenLeft and screenRight and screenBottom and screenTop)then
  place(tip,preferRight and'TOPLEFT'or'TOPRIGHT',panel,preferRight and'TOPRIGHT'or'TOPLEFT',preferRight and 8 or -8,0)
  return
 end
 if ownerLeft then
  left,right=math.min(left,ownerLeft),math.max(right,ownerRight)
  bottom,top=math.min(bottom,ownerBottom),math.max(top,ownerTop)
 end
 local alignLeft,alignRight,alignBottom,alignTop=rect(button)
 if button.setEditorSlot and alignLeft then
  left,right=math.min(left,alignLeft),math.max(right,alignRight)
  bottom,top=math.min(bottom,alignBottom),math.max(top,alignTop)
 end
 local scale=tip:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local width,height=tip:GetWidth()*scale,tip:GetHeight()*scale
 local gap=8
 local x,y
 local fitsRight=screenRight-right>=width+gap
 local fitsLeft=left-screenLeft>=width+gap
 if fitsRight and (preferRight or not fitsLeft)then x=right+gap
 elseif fitsLeft then x=left-gap-width
 else
  x=math.max(screenLeft,math.min(alignLeft or left,screenRight-width))
  if bottom-screenBottom>=height+gap then y=bottom-gap
  elseif screenTop-top>=height+gap then y=top+gap+height
  else tip:Hide();return end
 end
 y=y or math.max(screenBottom+height,math.min(alignTop or top,screenTop))
 placingTooltip=true
 place(tip,'TOPLEFT',UIParent,'BOTTOMLEFT',(x-screenLeft)/scale,(y-screenBottom)/scale)
 placingTooltip=nil
 if not tooltipResizeHooked and tip.HookScript and tip.GetOwner then
  tooltipResizeHooked=true
  tip:HookScript('OnSizeChanged',function(self)
   if self:IsShown()then R.PlaceSetTooltip(self:GetOwner())end
  end)
 end
end
local function tooltip(button)
 local item=button.item
 if not item or not GameTooltip then return end
 local opts=R.Data().options
 if not opts.ShowTooltips then return end
 local fixed=R.IsSetFlyoutTooltip(button)
 local anchor=fixed and'ANCHOR_NONE'or opts.TooltipFollow and'ANCHOR_CURSOR'or button.anchor
 GameTooltip:SetOwner(button,anchor)
 if item.slot then GameTooltip:SetInventoryItem('player',item.slot)
 elseif item.bag then GameTooltip:SetBagItem(item.bag,item.index)
 elseif item.link then GameTooltip:SetHyperlink(item.link)
 else GameTooltip:SetText(item.name)end
 if item.hint then GameTooltip:AddLine(item.hint,.75,.76,.8,true)end
 if item.id~=0 and opts.AllowHidden and not button.choose then GameTooltip:AddLine('Alt-click to hide this item.',.72,.77,.86)end
 GameTooltip:Show()
 if fixed then R.PlaceSetTooltip(button)end
 if E.GearRack then E.GearRack.WatchItemTooltip(button,tooltip)end
end
local function row(index)
 local button=buttons[index]
 if button then return button end
 button=CreateFrame('Button',nil,panel)
 button:SetSize(36,36)
 R.CreateItemArt(button)
 button:SetScript('OnEnter',tooltip)
 button:SetScript('OnLeave',closeTooltip)
 button:SetScript('OnClick',function(self)
  local item=self.item
  local callback,slot=self.choose,self.slot
  local combat=InCombatLockdown()
  if not item or not R.active or not owner or not owner:IsVisible()
   or combat and (callback or not R.CanSwapInCombat(slot))then return end
  if not callback and item.id~=0 and IsAltKeyDown()and R.Data().options.AllowHidden then
   if not combat then R.SetHidden(item.id,true)end
  elseif callback then callback(item.id,item)
  else R.Equip({[slot]=item.id})end
  R.CloseFlyout()
 end)
 buttons[index]=button
 return button
end
local function create()
 local frame=CreateFrame('Frame','StormUIGearFlyout',UIParent)
 frame:Hide();frame:SetFrameStrata('DIALOG');frame:SetClampedToScreen(true)
 frame:EnableMouse(true)
 E.CPA.SetPanelAppearance(frame,'popup')
 frame:HookScript('OnHide',function()
  stopFade()
  for _,button in ipairs(buttons)do closeTooltip(button)end
  local previous=owner
  owner=nil
  if previous and previous.OnGearFlyoutChanged then previous:OnGearFlyoutChanged()end
 end)
 E.CPA.RegisterEscapeWindow(frame)
 return frame
end
local ownerHooks=setmetatable({},{__mode='k'})
function R.ShowFlyout(anchor,slot,pitch,scale,choose,includeEmpty,setEditor)
 if not R.active or not anchor or not anchor:IsVisible()
  or InCombatLockdown()and (choose or not R.CanSwapInCombat(slot))then return end
 if owner==anchor and panel and panel:IsShown()then R.CloseFlyout();return end
 local choices=R.Choices(slot,choose~=nil,includeEmpty)
 if setEditor then choices[#choices+1]={id=0,name='Unequip',hint='Leave this slot empty when you equip the set.'}end
 if #choices==0 then R.CloseFlyout();return false end
 panel=panel or create()
 local options=R.Data().options
 pitch=math.max(36,math.min(56,tonumber(pitch)or 40))
 local factor=math.max(.5,math.min(2,tonumber(scale)or options.MenuScale or .85))
 local uiWidth,uiHeight=UIParent:GetWidth(),UIParent:GetHeight()
 local maxRows=math.max(1,math.min(12,math.floor((uiHeight*.72/factor-12)/pitch)))
 if options.SetMenuWrap then maxRows=math.max(1,math.min(maxRows,options.SetMenuWrapValue or 3))end
 local rows=math.min(maxRows,#choices)
 local center=anchor:GetCenter()
 local openLeft=not setEditor and center and center*(anchor:GetEffectiveScale()/UIParent:GetEffectiveScale())>uiWidth*.60
 local columns=math.ceil(#choices/rows)
 local width=columns*pitch+10
 local gap=setEditor and setFlyoutGap or 4
 local sideSpace=uiWidth*.72
 if setEditor and E.FrameRectInUI then
  local left,right=E.FrameRectInUI(anchor)
  local edgeLeft,edgeRight=E.FrameRectInUI(UIParent)
  if left and right and edgeLeft and edgeRight then
   local roomRight,roomLeft=edgeRight-right-gap-2,left-edgeLeft-gap-2
   openLeft=width*factor>roomRight and roomLeft>roomRight
   sideSpace=math.min(sideSpace,math.max(1,openLeft and roomLeft or roomRight))
  end
 end
 if width*factor>sideSpace then factor=sideSpace/width end
 stopFade()
 panel.setEditor,panel.openLeft,panel.openAlpha=setEditor,openLeft,options.Alpha or 1
 panel:SetScale(factor);panel:SetAlpha(setEditor and 0 or panel.openAlpha)
 panel:SetSize(width,rows*pitch+10)
 local offset=setEditor and gap/factor or gap
 place(panel,openLeft and'TOPRIGHT'or'TOPLEFT',anchor,openLeft and'TOPLEFT'or'TOPRIGHT',openLeft and-offset or offset,0)
 local previous=owner
 owner=anchor
 if not ownerHooks[anchor]then
  ownerHooks[anchor]=true
  anchor:HookScript('OnHide',function(self)if owner==self then R.CloseFlyout()end end)
 end
 for i,item in ipairs(choices)do
  local button=row(i)
  button.item,button.slot,button.choose,button.anchor=item,slot,choose,openLeft and'ANCHOR_LEFT'or'ANCHOR_RIGHT'
  place(button,'TOPLEFT',panel,'TOPLEFT',5+math.floor((i-1)/rows)*pitch,-5-((i-1)%rows)*pitch)
  R.PaintItemArt(button,item.id==0 and unequipIcon or item.icon,item.quality)
  button:Show()
 end
 for i=#choices+1,#buttons do buttons[i].item=nil;buttons[i]:Hide()end
 panel:Show()
 local changed=anchor.OnGearFlyoutChanged
 if changed then changed(anchor)end
 if previous and previous.OnGearFlyoutChanged and previous.OnGearFlyoutChanged~=changed then
  previous:OnGearFlyoutChanged()
 end
 if setEditor then
  fadeTo(panel.openAlpha,.09,false)
  if GameTooltip and GameTooltip:IsOwned(anchor)and anchor.ShowGearTooltip then anchor:ShowGearTooltip()end
 end
 return true
end

local function slotTooltip(button)
 if not GameTooltip or not R.Data().options.ShowTooltips then return end
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 if not GameTooltip:SetInventoryItem('player',button.slot)then
  GameTooltip:SetText(R.SlotNames[button.slot])
 end
 GameTooltip:AddLine('Left-click to use. Right-click to swap. Shift-drag to move.',.72,.77,.86,true)
 GameTooltip:Show()
end
local function makeSlotButton(slot)
 local button=CreateFrame('Button','StormUIGearSlot'..slot,UIParent,'SecureActionButtonTemplate')
 button:Hide()
 button.slot=slot
 button:SetSize(36,36)
 button:SetClampedToScreen(true)
 button:SetMovable(true)
 button:RegisterForClicks('LeftButtonUp','RightButtonUp')
 button:RegisterForDrag('LeftButton')
 button:SetAttribute('type1','item');button:SetAttribute('slot',slot)
 -- Shift-click is reserved for positioning, including a drag that ends in place.
 button:SetAttribute('shift-type1','')
 button:SetNormalTexture(emptyRim)
 button:SetPushedTexture([[Interface\Buttons\UI-Quickslot-Depress]])
 button:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]],'ADD')
 button.icon=button:CreateTexture(nil,'BACKGROUND')
 button.icon:SetAllPoints(button)
 button.cooldown=CreateFrame('Cooldown',nil,button,'CooldownFrameTemplate')
 button.cooldown:SetAllPoints(button)
 button:SetScript('OnEnter',slotTooltip)
 button:SetScript('OnLeave',closeTooltip)
 button:SetScript('OnHide',closeTooltip)
 button:SetScript('PostClick',function(self,mouse)
  if mouse=='RightButton'then R.ShowFlyout(self,slot)end
 end)
 button:SetScript('OnDragStart',function(self)
  if R.active and not InCombatLockdown()and IsShiftKeyDown()then
   R.CloseFlyout()
   self.moving=true
   self:StartMoving()
  end
 end)
 button:SetScript('OnDragStop',function(self)
  if not self.moving then return end
  self:StopMovingOrSizing()
  self.moving=nil
  local cx,cy=UIParent:GetCenter()
  local x,y=self:GetCenter()
  if not(x and cx)then return end
  local layout=R.Data().floatingSlots[slot]
  if layout then layout.x,layout.y=x-cx,y-cy end
 end)
 return button
end
function R.PaintSlotButtons()
 for slot,button in pairs(slotButtons)do
  if button:IsShown()then
   local icon=GetInventoryItemTexture('player',slot)
   if button.texture~=icon then
    button.texture=icon
    button.icon:SetTexture(icon)
    button:SetNormalTexture(icon and quickslot or emptyRim)
   end
   if GetInventoryItemCooldown then
    local start,duration,enabled=GetInventoryItemCooldown('player',slot)
    if start~=button.start or duration~=button.duration or enabled~=button.enabled then
     button.start,button.duration,button.enabled=start,duration,enabled
     if CooldownFrame_SetTimer then CooldownFrame_SetTimer(button.cooldown,start or 0,duration or 0,enabled or 0)end
    end
   end
  end
 end
end
function R.RefreshSlotButtons()
 if InCombatLockdown()then return end
 local layouts=R.Data().floatingSlots
 for slot=1,19 do
  local button,layout=slotButtons[slot],layouts[slot]
  if R.active and R.CanFloatSlot(slot)and type(layout)=='table'and layout.shown then
   if not button then button=makeSlotButton(slot);slotButtons[slot]=button end
   if not button.moving then
    local index=slot-1
    local x=tonumber(layout.x)or -216+(index%5)*39
    local y=tonumber(layout.y)or 96-math.floor(index/5)*39
    place(button,'CENTER',UIParent,'CENTER',x,y)
   end
   button:Show()
  elseif button then button:Hide()end
 end
 R.PaintSlotButtons()
end
