do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
if not C or not C.RegisterModule then return end
local M={}
E.GearRack=M
E.ItemRackIntegration=M -- Older Storm UI modules use this integration key.
local driver
local id='itemrack'
local slots={13,14}
local examples={[[Interface\Icons\INV_Jewelry_Talisman_08]],[[Interface\Icons\INV_Jewelry_TrinketPVP_01]]}
local fallback=[[Interface\PaperDoll\UI-PaperDoll-Slot-Trinket]]
local actionSize,actionRimSize=36,66
local actionRim=[[Interface\Buttons\UI-Quickslot2]]
local defaults={enabled=false,bagDowngrades=true,trinkets=false,fadeNearReady=false,readySeconds=10,showText=true,
 readyGlow=true,vertical=false,size=actionSize,spacing=5,scale=1,swapSpacing=4,x=263,y=-105}
local tooltipDriver
local itemTooltip={}
function M.IsItemComparisonModified()
 if IsModifiedClick then return not not IsModifiedClick('COMPAREITEMS')end
 return IsShiftKeyDown and not not IsShiftKeyDown()or false
end
local function stopWatchingItemTooltip()
 itemTooltip.owner,itemTooltip.paint,itemTooltip.a,itemTooltip.b,itemTooltip.c=nil,nil,nil,nil,nil
 tooltipDriver:UnregisterEvent('MODIFIER_STATE_CHANGED')
end
local function refreshItemComparison()
 local owner,paint=itemTooltip.owner,itemTooltip.paint
 if not owner or not GameTooltip:IsShown()or not GameTooltip:IsOwned(owner)or not owner:IsVisible()then
  stopWatchingItemTooltip()
  return
 end
 if itemTooltip.modified==M.IsItemComparisonModified()then return end
 local a,b,c=itemTooltip.a,itemTooltip.b,itemTooltip.c
 -- The native hide handler also clears the shopping tooltips.
 GameTooltip:Hide()
 paint(owner,a,b,c)
end
function M.WatchItemTooltip(owner,paint,a,b,c)
 if not owner or not GameTooltip:IsOwned(owner)then return end
 if not tooltipDriver then
  tooltipDriver=CreateFrame('Frame')
  tooltipDriver:SetScript('OnEvent',refreshItemComparison)
  GameTooltip:HookScript('OnHide',stopWatchingItemTooltip)
 end
 if not itemTooltip.owner then tooltipDriver:RegisterEvent('MODIFIER_STATE_CHANGED')end
 itemTooltip.owner,itemTooltip.paint,itemTooltip.a,itemTooltip.b,itemTooltip.c=owner,paint,a,b,c
 itemTooltip.modified=M.IsItemComparisonModified()
end
local function settings()
 local s=E.Settings(id)
 if not s.actionSlotSizeV1 then
  if s.size==34 then s.size=defaults.size end
  s.actionSlotSizeV1=true
 end
 for k,v in pairs(defaults)do if s[k]==nil then s[k]=v end end
 return s
end
local function provider()
 return E.GearRackRuntime
end
function M.GetSwapProfile()
 local s=E.Settings(id)
 if s.enabled then return s,E.Profiles and E.Profiles.activeName end
end
local function activeProvider()
 local r=provider()
 if r and r.active and M.GetSwapProfile()then return r end
end
local function equipmentSet(name,set)
 return type(name)=='string'and name~=''and name:sub(1,1)~='~'
  and type(set)=='table'and type(set.equip)=='table'and next(set.equip)~=nil
end
local function canListSet(r,name,set,includeHidden)
 return equipmentSet(name,set)and (includeHidden or not r.Data().options.AllowHidden or not set.hidden)
end
-- A visual comparison only. Never feed these hints to selling or destruction.
local bagHints,bagHooks,bagIndex={},false,nil
local fishingPole=6256
local tools={[2901]=true,[5956]=true,[6219]=true,[fishingPole]=true,[7005]=true,[40772]=true,[40892]=true,[40893]=true}
local twoHandedWeapons={Staff=true,Staves=true,Polearms=true,
 ['Two-Handed Axes']=true,['Two-Handed Maces']=true,['Two-Handed Swords']=true}
local function isFishingPole(subclass,classID,subclassID)
 if subclass=='Fishing Poles'then return true end
 if classID==2 and type(subclassID)=='number'then return subclassID==20 end
 -- Wrath returns localized subclass names without numeric IDs. Known weapon
 -- subclasses can be classified before the reference pole enters the cache.
 if not subclass or subclass==''then return end
 if twoHandedWeapons[subclass]then return false end
 local fishing=GetItemSubClassInfo and GetItemSubClassInfo(2,20)
 if not fishing or fishing==''then fishing=select(7,GetItemInfo(fishingPole))end
 if fishing and fishing~=''then return subclass==fishing end
end
-- Bag hints must keep protecting gear after an enchant, gem or instance
-- ID changes. Preserve random suffixes and leave exact swap matching alone.
local function bagKey(item)
 if type(item)~='string'or item==''then return end
 local base,variant=item:match('^(%d+):[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([%-0-9]*)')
 if base then return base..':'..(tonumber(variant)or 0)end
 return item
end
local function indexGear(r)
 local saved={}
 for name,set in pairs(r.Data().sets)do
  if equipmentSet(name,set)then
   for _,item in pairs(set.equip)do
    local key=bagKey(r.ItemID(item))
    if key and (not saved[key]or name<saved[key])then saved[key]=name end
   end
  end
 end
 return saved
end
local function bagGearStatus(r,bag,slot)
 if not r or not M.config or M.config.bagDowngrades==false then return end
 local link=GetContainerItemLink(bag,slot)
 if not link then return end
 if not bagIndex then bagIndex={saved=indexGear(r),waiting={}}end
 if not next(bagIndex.saved)or bagIndex.saved[bagKey(r.ItemID(link))]then return end
 local base=r.BaseID(link)
 if base==0 then return end
 if tools[base]then return 'tool'end
 local _,_,quality,_,_,_,subclass,_,loc,_,price,classID,subclassID=GetItemInfo(link)
 if not loc or not quality or not price then
  _,_,quality,_,_,_,subclass,_,loc,_,price,classID,subclassID=GetItemInfo(base)
 end
 if not loc or not quality or not price then bagIndex.waiting[base]=true;return end
 if loc==''or loc=='INVTYPE_BAG'or loc=='INVTYPE_QUIVER'or loc=='INVTYPE_AMMO'then return end
 local unknownWeapon
 if loc=='INVTYPE_2HWEAPON'then
  local pole=isFishingPole(subclass,classID,subclassID)
  if pole then return 'tool'end
  unknownWeapon=pole==nil
 end
 if price<=0 then return 'noPrice'end
 if quality>=5 then return 'quality'end
 if GetContainerItemQuestInfo then
  local quest,questID=GetContainerItemQuestInfo(bag,slot)
  if quest==1 or quest==true or (tonumber(questID)or 0)>0 then return 'quest'end
 end
 if unknownWeapon then
  bagIndex.waiting[subclass and subclass~=''and fishingPole or base]=true
  return
 end
 return 'outside'
end
local function paintBag(frame)
 if not frame or not frame:IsShown()or not frame:GetName()then return end
 local bag=frame:GetID()
 local r=bag and bag>=0 and bag<=(NUM_BAG_SLOTS or 4)and activeProvider()
 for i=1,frame.size or 0 do
  local button=_G[frame:GetName()..'Item'..i]
  if button then
   local hint=bagHints[button]
   if r and button:IsShown()and bagGearStatus(r,bag,button:GetID())=='outside'then
    if not hint then
     hint=CreateFrame('Frame',nil,button)
     hint:EnableMouse(false);hint:SetSize(13,13)
     hint:SetPoint('TOPRIGHT',button,'TOPRIGHT',-2,-2)
     local coin=hint:CreateTexture(nil,'ARTWORK');coin:SetAllPoints(hint)
     local art=[[Interface\Icons\INV_Misc_Coin_01]]
     if SetPortraitToTexture then SetPortraitToTexture(coin,art)
     else coin:SetTexture([[Interface\MoneyFrame\UI-GoldIcon]])end
     local rim=hint:CreateTexture(nil,'OVERLAY')
     rim:SetTexture([[Interface\Minimap\MiniMap-TrackingBorder]])
     rim:SetTexCoord(0,40/64,0,40/64);rim:SetSize(18,18)
     rim:SetPoint('CENTER',hint,'CENTER',0,0)
     bagHints[button]=hint
    end
    hint:SetFrameLevel(button:GetFrameLevel()+1)
    hint:Show()
   elseif hint then hint:Hide()end
  end
 end
end
function M.BagSetIndex()
 local r=activeProvider()
 if not r then return end
 return indexGear(r),function(link)return bagKey(r.ItemID(link))end
end
local function paintOpenBags(changedBag)
 for i=1,NUM_CONTAINER_FRAMES or 13 do
  local frame=_G['ContainerFrame'..i]
  if frame and (changedBag==nil or frame:GetID()==changedBag)then paintBag(frame)end
 end
end
local function refreshBagHints()
 bagIndex=nil
 if M.config and M.config.enabled and M.config.bagDowngrades~=false then paintOpenBags()
 else for _,hint in pairs(bagHints)do hint:Hide()end end
end
local function refreshBagSets()
 refreshBagHints()
 local unified=E.Bags and E.Bags.Unified
 if unified and unified.RefreshCategories then unified.RefreshCategories()end
end
local function hasPendingBagItems()
 return bagIndex and next(bagIndex.waiting)
end
local function setupBagHints(r)
 if r and not bagHooks and hooksecurefunc then
  bagHooks=true
  if ContainerFrame_Update then hooksecurefunc('ContainerFrame_Update',paintBag)end
  if ContainerFrame_OnShow then
   hooksecurefunc('ContainerFrame_OnShow',function(frame)
    if hasPendingBagItems()then refreshBagHints()else paintBag(frame)end
   end)
  end
  hooksecurefunc(r,'SaveSet',refreshBagSets)
  hooksecurefunc(r,'DeleteSet',refreshBagSets)
 end
 for _,event in ipairs({'GET_ITEM_INFO_RECEIVED','BAG_UPDATE'})do
  if r and M.config.bagDowngrades~=false then driver:RegisterEvent(event)
  else driver:UnregisterEvent(event)end
 end
 refreshBagSets()
end
local bagTooltipHooked,bagSetLine
local bagGearDetails={
 tool='Protected profession tool',
 noPrice='This item has no vendor value.',
 quality='High-rarity gear is protected.',
 quest='Protected quest item',
}
local function appendBagSetLine(tooltip,bag,slot)
 if bagSetLine or type(bag)~='number'or bag<0 or bag>(NUM_BAG_SLOTS or 4)then return end
 local owner=tooltip:GetOwner()
 local name=owner and owner.GetName and owner:GetName()
 if not name or not name:match('^ContainerFrame%d+Item%d+$')then return end
 if owner:GetID()~=slot or owner:GetParent():GetID()~=bag then return end
 local r=activeProvider()
 local sets=r and r.Data().sets
 if not sets then return end
 local item=r.GetID(bag,slot)
 if not item or item==0 then return end
 local key=bagKey(r.ItemID(item))
 if not key then return end
 local matching
 for setName,set in pairs(sets)do
  if equipmentSet(setName,set)then
   for _,saved in pairs(set.equip)do
    if bagKey(r.ItemID(saved))==key then
     matching=matching or {}
     matching[#matching+1]=setName
     break
    end
   end
  end
 end
 local text,marked
 if matching then
  table.sort(matching)
  text=(#matching==1 and 'Gear set: 'or 'Gear sets: ')..table.concat(matching,', ')
 else
  local status=bagGearStatus(r,bag,slot)
  marked=status=='outside'
  if marked then text='Outside your saved sets · Review before selling'
  else text=bagGearDetails[status] end
 end
 if not text then return end
 bagSetLine=true
 if marked then tooltip:AddLine(text,1,.82,.35,true)
 else tooltip:AddLine(text,.86,.77,.53,true)end
 tooltip:Show()
end
local function hookBagSetTooltip()
 if bagTooltipHooked or not GameTooltip or not GameTooltip.SetBagItem or not hooksecurefunc then return end
 bagTooltipHooked=true
 local function clear()bagSetLine=nil end
 GameTooltip:HookScript('OnTooltipCleared',clear)
 GameTooltip:HookScript('OnHide',clear)
 hooksecurefunc(GameTooltip,'SetBagItem',appendBagSetLine)
end
function M.GetEquippedSet(includeHidden)
 local r=activeProvider()
 if not r then return end
 local sets=r.Data().sets
 local current=r.current
 if canListSet(r,current,sets[current],includeHidden)and r.IsSetEquipped(current)then return current end
 local name,bestSize=nil,0
 for candidate,set in pairs(sets)do
  if canListSet(r,candidate,set,includeHidden)and r.IsSetEquipped(candidate)then
   local size=0
   for _ in pairs(set.equip)do size=size+1 end
   if size>bestSize or(size==bestSize and candidate<name)then name,bestSize=candidate,size end
  end
 end
 return name
end
function M.RefreshMinimapSet()
 if not E.SetGearRackMinimapIcon then return end
 local r=provider()
 local queued=M.queuedSet or (r and r.transaction and r.transaction.request)
 local sets=r and r.Data().sets
 local name
 if queued then name=queued.previousSet else name=M.GetEquippedSet()end
 local icon=name and sets[name]and sets[name].icon
 local pending=queued and sets[queued.name]
 M.minimapSet=name
 E.SetGearRackMinimapIcon(name,icon,pending and queued.name,pending and pending.icon)
end
function M.AppendMinimapSets(options)
 local r=activeProvider()
 if not r then return end
 M.RefreshMinimapSet()
 local entries={}
 for name,set in pairs(r.Data().sets)do
  if canListSet(r,name,set)then
   entries[#entries+1]={value='gear:'..name,label=name,icon=set.icon,selected=name==M.minimapSet}
  end
 end
 if #entries==0 then return end
 table.sort(entries,function(left,right)
  local a,b=left.label:lower(),right.label:lower()
  if a==b then return left.label<right.label end
  return a<b
 end)
 options[#options+1]={heading=true,label='Equipment sets'}
 for _,entry in ipairs(entries)do
  if M.queuedSet and entry.label==M.queuedSet.name then entry.label=entry.label..' (queued)'end
  options[#options+1]=entry
 end
 if M.queuedSet then options[#options+1]={value='gearCancel',label='Cancel queued swap'}end
end
function M.CancelMinimapSet()
 local r=provider()
 return r and r.CancelQueuedSet()or false
end
local function equipSet(name,includeHidden)
 local r=activeProvider()
 local set=r and r.Data().sets[name]
 if not r or not canListSet(r,name,set,includeHidden)then return false end
 return r.EquipSet(name,false,true)
end
function M.EquipMinimapSet(name)return equipSet(name)end
function M.EquipSet(name)return equipSet(name,true)end
local engineName,optionsName='StormUIGearRack','StormUIGearRackOptions'
local unavailable='Storm UI’s Gear Rack runtime is unavailable. Reopen WoW after installing the full addon.'
function M.Available()
 return (provider()~=nil or GetAddOnInfo and GetAddOnInfo(engineName)==engineName)or false
end
function M.CanPreview()return M.Available()and settings().trinkets end
function M.TrinketsHidden()return settings().trinketsHidden==true end
function M.SetTrinketsHidden(value)settings().trinketsHidden=value or nil end
function M.CanQuickBindTrinkets()
 local s=M.config
 return M.live~=nil and s and s.enabled and s.trinkets and not s.trinketsHidden
end
function M.TrinketBinding(button)
 if not M.CanQuickBindTrinkets()then return end
 for index,trinket in ipairs(M.live.buttons)do
  if trinket==button then return 'CLICK '..trinket:GetName()..':LeftButton','Trinket '..index end
 end
end
local function ensureRuntime()
 local r=provider()
 if not r and LoadAddOn then LoadAddOn(engineName);r=provider()end
 if not r then return nil,unavailable end
 if not r.active and not r.SetActive(true)then return nil,'Enable Gear Rack outside combat.'end
 return r
end
local function ownsMenu(owner)
 return owner=='StormUITrinket13'or owner=='StormUITrinket14'
end
local function closeMenu()
 local r=provider()
 if r and r.CloseFlyout then r.CloseFlyout()end
end
function M.SwapMenuLayout(owner)
 if not ownsMenu(owner)then return end
 local s=settings()
 return 36+s.swapSpacing,s.swapScale and s.swapScale/100 or nil
end
local function swapMenu(button)
 local r=activeProvider()
 if r and r.ShowFlyout and not InCombatLockdown()then
  r.ShowFlyout(button,button.slot,M.SwapMenuLayout(button:GetName()))
 end
end
local function showTrinketTooltip(button)
 if not GameTooltip then return end
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 local hasItem=GameTooltip:SetInventoryItem('player',button.slot)
 if not hasItem then GameTooltip:SetText(button.slot==13 and'Trinket 1'or'Trinket 2')end
 GameTooltip:AddLine('Left-click to use. Right-click to swap.',.82,.85,.91,true)
 GameTooltip:Show()
 if hasItem then M.WatchItemTooltip(button,showTrinketTooltip)end
end
local function button(parent,index,sample)
 local slot=slots[index]
 local name=not sample and ('StormUITrinket'..slot)or nil
 local b=CreateFrame('Button',name,parent,not sample and'SecureActionButtonTemplate'or nil)
 b.slot=slot
 b.icon=b:CreateTexture(nil,'BACKGROUND')
 b.icon:SetAllPoints(b);b.texture=false
 b:SetNormalTexture(actionRim)
 b.border=b:GetNormalTexture()
 b:SetPushedTexture([[Interface\Buttons\UI-Quickslot-Depress]])
 b:SetHighlightTexture([[Interface\Buttons\ButtonHilight-Square]],'ADD')
 b.cooldown=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate')
 b.cooldown.noCooldownCount=true
 local overlay=CreateFrame('Frame',nil,b);overlay:SetAllPoints(b);overlay:SetFrameLevel(b.cooldown:GetFrameLevel()+2)
 b.text=overlay:CreateFontString(nil,'OVERLAY');b.text:SetPoint('CENTER');C.Font(b.text,12,'OUTLINE')
 b.glow=overlay:CreateTexture(nil,'OVERLAY');b.glow:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
 b.glow:SetBlendMode('ADD');b.glow:SetVertexColor(.45,1,.55,.65)
 b.glow:SetPoint('TOPLEFT',b,'TOPLEFT',-8,8);b.glow:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',8,-8);b.glow:Hide()
 if not sample then
  b:SetAttribute('type1','item');b:SetAttribute('slot',slot)
  b:RegisterForClicks('LeftButtonUp','RightButtonUp')
  b:SetScript('PostClick',function(self,mouse)
   if mouse=='RightButton'then return swapMenu(self)end
   local r=provider()
   if r and r.TrackUse and self.usable then r.TrackUse(self.slot)end
  end)
  b:SetScript('OnEnter',function(self)
   self.hover=true;M.Refresh()
   showTrinketTooltip(self)
  end)
  b:SetScript('OnLeave',function(self)
   self.hover=nil;if GameTooltip and GameTooltip:IsOwned(self)then GameTooltip:Hide()end
   M.Refresh()
  end)
 end
 return b
end
local function create(sample)
 local frame=CreateFrame('Frame',nil,UIParent)
 frame:SetClampedToScreen(true);frame:SetMovable(sample);frame:Hide()
 frame.buttons={button(frame,1,sample),button(frame,2,sample)}
 return frame
end
local function arrange(frame,s)
 local scale=math.max(.25,math.min(2,s.scale or 1))
 local size,spacing=s.size,s.spacing
 local artScale=size/actionSize
 local rimSize=actionRimSize*artScale
 frame:SetScale(scale)
 frame:SetSize(s.vertical and size or size*2+spacing,s.vertical and size*2+spacing or size)
 if not frame.stormLayoutDragging then
  frame:ClearAllPoints();frame:SetPoint('CENTER',UIParent,'CENTER',s.x/scale,s.y/scale)
 end
 for i,b in ipairs(frame.buttons)do
  b:SetSize(size,size);b:ClearAllPoints()
  b:SetPoint('TOPLEFT',frame,'TOPLEFT',s.vertical and 0 or (i-1)*(size+spacing),s.vertical and -(i-1)*(size+spacing)or 0)
  b.border:SetSize(rimSize,rimSize);b.border:ClearAllPoints()
  b.border:SetPoint('CENTER',b,'CENTER',0,-artScale)
  b.cooldown:SetSize(size,size);b.cooldown:ClearAllPoints()
  b.cooldown:SetPoint('CENTER',b,'CENTER',0,-artScale)
 end
end
local function render(b,s,texture,usable,start,duration,enabled,now,sample)
 local remaining=usable and duration and math.max(0,(start or 0)+duration-now)or 0
 local cooling=remaining>0
 local ready=usable and not cooling and enabled~=0
 if b.texture~=texture then
  b.texture=texture
  if texture then b.icon:SetTexture(texture)
  else b.icon:SetTexture(.04,.04,.04,1)end
 end
 local desat=usable and not ready
 if b.desat~=desat then b.desat=desat;b.icon:SetDesaturated(not not desat)end
 local glow=ready and s.readyGlow
 if b.glowing~=glow then b.glowing=glow;if glow then b.glow:Show()else b.glow:Hide()end end
 if b.start~=start or b.duration~=duration or b.cooldownEnabled~=enabled or b.cooling~=cooling then
  b.start,b.duration,b.cooldownEnabled,b.cooling=start,duration,enabled,cooling
  CooldownFrame_SetTimer(b.cooldown,cooling and start or 0,cooling and duration or 0,cooling and 1 or 0)
 end
 local D=E.Cooldowns
 local policy=D and D.Policy and D.Policy('trinkets')
 local opacity=policy and policy.alpha or D and D.SwipeOpacity and D.SwipeOpacity(true)or 1
 if opacity~=b.swipeOpacity then b.cooldown:SetAlpha(opacity);b.swipeOpacity=opacity end
 local numbers=policy and policy.text or not policy and s.showText
 local text=''
 if cooling and numbers then
  text=policy and D.Format(remaining)or (remaining>=60 and ('%dm'):format(math.ceil(remaining/60))or tostring(math.ceil(remaining)))
 end
 if b.label~=text then b.label=text;b.text:SetText(text)end
 if text~=''and D and D.SetCountdownColor then D.SetCountdownColor(b.text,remaining)end
 local goal=s.fadeNearReady and cooling and remaining>s.readySeconds and not b.hover and .22 or 1
 local alpha=b.alphaValue
 local animating
 if b.goal~=goal then b.goal,b.alphaFrom,b.alphaAt=goal,alpha or goal,now end
 if sample or b.alphaFrom==goal then alpha=goal
 elseif alpha~=goal then
  local change=math.max(0,math.min(1,(now-b.alphaAt)/.16))
  alpha=b.alphaFrom+(goal-b.alphaFrom)*change
  animating=change<1
 end
 if b.alphaValue~=alpha then b:SetAlpha(alpha);b.alphaValue=alpha end
 -- No refresh work for passive or ready items. A long dimmed cooldown can
 -- sleep until its threshold when its numeric readout is disabled.
 if animating then return .035 end
 if cooling then
  if goal<1 and not numbers then return math.max(.035,remaining-s.readySeconds)end
  return math.max(.035,remaining-math.ceil(remaining)+1)
 end
end
function M.RefreshTimerPresentation()
 M.Refresh()
 if not M.previewing or not M.sample or not M.config then return end
 local now=GetTime()
 for _,b in ipairs(M.sample.buttons)do
  if b.texture then render(b,M.config,b.texture,true,b.start,b.duration,b.cooldownEnabled,now,true)end
 end
end
local interval,deadline
local function tick(self)
 if GetTime()>=deadline then M.Refresh()end
end
local events={'UNIT_INVENTORY_CHANGED','BAG_UPDATE_COOLDOWN','ACTIONBAR_UPDATE_COOLDOWN'}
local setEvents={'PLAYER_EQUIPMENT_CHANGED','PLAYER_ENTERING_WORLD'}
driver=CreateFrame('Frame')
function M.Refresh(gearChanged)
 local frame,s=M.live,M.config
 local visible=not not(frame and frame:IsShown() and s and s.enabled and s.trinkets and not s.trinketsHidden and not M.previewing)
 if M.listening~=visible then
  for _,event in ipairs(events)do if visible then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
  M.listening=visible
 end
 if not visible then
  if interval then driver:SetScript('OnUpdate',nil);interval=nil end
  return
 end
 local now=GetTime()
 local nextUpdate
 for _,b in ipairs(frame.buttons)do
  if gearChanged then
   local link=GetInventoryItemLink('player',b.slot)
   if b.link~=link or not b.itemTexture then
    b.link=link;b.itemTexture=link and (GetInventoryItemTexture and GetInventoryItemTexture('player',b.slot)or fallback)
   end
   b.usable=link and GetItemSpell and GetItemSpell(link)~=nil or false
  end
  local start,duration,enabled=GetInventoryItemCooldown('player',b.slot)
  local wait=render(b,s,b.itemTexture,b.usable or (duration or 0)>0,start,duration,enabled,now)
  if wait and (not nextUpdate or wait<nextUpdate)then nextUpdate=wait end
 end
 if nextUpdate then deadline=now+nextUpdate end
 if not not interval~=not not nextUpdate then driver:SetScript('OnUpdate',nextUpdate and tick or nil)end
 interval=nextUpdate
end
function M.ApplySettings()
 local s=settings();M.config=s
 local profile,profileName=M.GetSwapProfile()
 if M.queuedSet and (M.queuedSet.profile~=profile or M.queuedSet.profileName~=profileName)then M.CancelMinimapSet()end
 if InCombatLockdown()then
  if not s.enabled then M.RefreshMinimapSet()end
  if not s.enabled or s.bagDowngrades==false then refreshBagHints()end
  if not s.enabled or not s.trinkets or s.trinketsHidden then M.Refresh()end
  M.pending=true;driver:RegisterEvent('PLAYER_REGEN_ENABLED');return true
 end
 M.pending=nil;driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
 local r,message
 if s.enabled then
  r,message=ensureRuntime()
  if r then hookBagSetTooltip()end
 end
 M.runtimeMessage=message
 setupBagHints(r)
 local wanted=r and s.trinkets
 if wanted then
  if not M.live then M.live=create(false)end
  arrange(M.live,s)
  if not M.previewing and not s.trinketsHidden then M.live:Show()
  else M.live:Hide()end
 elseif M.live then closeMenu();M.live:Hide()end
 if M.listeningForSets~=not not r then
  for _,event in ipairs(setEvents)do if r then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
  M.listeningForSets=not not r
 end
 M.RefreshMinimapSet()
 M.Refresh(true)
 if M.previewing then
  if wanted then M.Preview(true)
  else M.previewing=nil;M.sample:Hide()end
 end
 if M.RefreshTrinketEditor then M.RefreshTrinketEditor()end
 if M.ApplyCharacterSheet then M.ApplyCharacterSheet(s.enabled)end
 if not s.enabled then
  local engine=provider()
  if engine and engine.active then engine.SetActive(false)end
 end
 return true
end
function M.Preview(value)
 if value then
  if not M.Available()then return false,unavailable end
  if InCombatLockdown()then return false,'Preview trinkets outside combat.'end
  local s=settings()
  if not s.enabled or not s.trinkets then return false,'Enable Trinket Mode first.'end
  M.previewing=true
  closeMenu();if M.live then M.live:Hide()end
  if not M.sample then M.sample=create(true)end
  arrange(M.sample,s);M.sample:Show()
  local now=GetTime()
  for i,b in ipairs(M.sample.buttons)do
   local live=M.live and M.live.buttons[i]
   local texture=live and live.link and live.itemTexture or examples[i]
   render(b,s,texture,true,i==1 and now-2 or 0,i==1 and 10 or 0,1,now,true)
   if s.trinketsHidden then b:Hide()else b:Show()end
  end
  M.Refresh()
  return true
 end
 M.previewing=nil
 if M.sample then M.sample:Hide()end
 M.ApplySettings()
 return true
end
function M.Place(dx,dy,factor)
 local s=settings()
 s.x=s.x+dx;s.y=s.y+dy;s.scale=math.max(.25,math.min(2,s.scale*factor))
end
function M.Scale()return settings().scale end
function M.SetScale(percent)settings().scale=math.max(.25,math.min(2,percent/100))end
function M.IsUnlocked()
 local setup=E.Setup
 return setup and setup.layoutEditing and setup.editingGearRack or false
end
function M.Unlock(wanted)
 if InCombatLockdown()then return false,'Arrange trinkets outside combat.'end
 local setup=E.Setup
 if not setup or not setup.StartArrangement then return false,'Arrange Frames is unavailable.'end
 if wanted then
  if M.IsUnlocked()then return true end
  local ok,message=setup.StartArrangement(id)
  if ok and M.IsUnlocked()then
   if M.CloseCharacterSheet then M.CloseCharacterSheet()end
   return true
  end
  return false,message or'Lock the current layout before arranging trinkets.'
 end
 if not M.IsUnlocked()then return true end
 if setup.globalLayout then return setup.Finish()end
 setup.ClosePreviews()
 E.OpenSetup()
 return true
end
function M.ResetPositions()
 local s=settings();s.x,s.y,s.scale=defaults.x,defaults.y,defaults.scale
 return M.ApplySettings()
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event,unit)
 if event=='GET_ITEM_INFO_RECEIVED'then
  if bagIndex and bagIndex.waiting[tonumber(unit)]then refreshBagHints()end
 elseif event=='BAG_UPDATE'then
  if type(unit)=='number'and unit>=0 and unit<=(NUM_BAG_SLOTS or 4)then
   -- Retry missing item data on clients that skip the item-info event.
   if hasPendingBagItems()then refreshBagHints()else paintOpenBags(unit)end
  end
 elseif event=='PLAYER_LOGIN'then self:UnregisterEvent(event);M.ApplySettings()
 elseif event=='PLAYER_REGEN_ENABLED'then M.ApplySettings()
 elseif event=='PLAYER_EQUIPMENT_CHANGED'or event=='PLAYER_ENTERING_WORLD'then
  local r=activeProvider()
  if not(r and r.transaction)then M.RefreshMinimapSet()end
  if M.config and M.config.bagDowngrades~=false then refreshBagHints()end
  M.Refresh(true)
 elseif event~='UNIT_INVENTORY_CHANGED'or unit=='player'then
  M.Refresh(event=='UNIT_INVENTORY_CHANGED')
 end
end)

local numeric={
 Alpha={min=.1,max=1,step=.05},
 MenuScale={min=.5,max=2,step=.05},
 SetMenuWrapValue={min=1,max=30,step=1},
}
function M.GetOption(path)
 if path=='trinketScale'then return M.Scale()*100 end
 local r=provider()
 if path=='swapScale'then return settings().swapScale or (r and r.Data().options.MenuScale or .85)*100 end
 local key=path:match('^native%.(%w+)$')
 if key and r then return r.Data().options[key]end
end
function M.SetOption(path,value)
 if path=='trinketScale'or path=='swapScale'then
  if InCombatLockdown()then return false,'Change trinket settings outside combat.'end
  if path=='trinketScale'then M.SetScale(value)else settings().swapScale=value end
  return true
 end
 local key=path:match('^native%.(%w+)$')
 if not key then return nil end
 local r=provider()
 if not r then return false,unavailable end
 if InCombatLockdown()then return false,'Change Gear Rack options outside combat.'end
 local values=r.Data().options
 local range=numeric[key]
 if range then
  local number=tonumber(value)
  if not number then return false,'Enter a valid number.'end
  number=math.max(range.min,math.min(range.max,number))
  if range.step==1 then number=math.floor(number+.5)end
  values[key]=number
  closeMenu()
  return true
 end
 if type(values[key])~='boolean'then return false,'Unsupported Gear Rack option.'end
 values[key]=not not value
 closeMenu()
 r.Schedule()
 return true
end
local function openOptions(tab)
 if InCombatLockdown()then return false,'Open Gear Rack outside combat.'end
 if not settings().enabled then return false,'Enable Gear Rack first.'end
 local r,message=ensureRuntime()
 if not r then return false,message end
 if not r.GetEditor then
  if LoadAddOn then LoadAddOn(optionsName)end
  if not r.GetEditor then return false,'Storm UI’s Gear Rack editor is unavailable. Reopen WoW after installation.'end
 end
 if M.OpenCharacterOptions and M.OpenCharacterOptions(r.GetEditor(),tab or 1)then return true end
 return false,'Open the Character sheet to configure Gear Rack.'
end
M.OpenOptions=openOptions
local function editor(label,tab)
 return {type='action',label=label,visible=M.Available,action=function()return openOptions(tab)end}
end
local function view(key,label,kind,min,max,step,tooltip)
 return {key=key,label=label,type=kind or'toggle',default=defaults[key],min=min,max=max,step=step,tooltip=tooltip,
  visible=function()return M.Available()and (key=='trinkets'or settings().trinkets)end}
end
local function startTrinketBind()
 local I=E.Interface
 if I and I.StartQuickBind and M.CanQuickBindTrinkets()and I.StartQuickBind()then return true end
 return false,'Show your trinkets and start Bind Mode outside combat.'
end
M.TrinketEditorFields={
 view('vertical','Vertical layout'),
 view('trinketScale','Bar scale (%)','range',25,200,5,'100% matches the stock action-button size with the default icon size.'),
 view('size','Icon size','range',20,64,1),
 view('spacing','Icon spacing','range',0,20,1),
 view('swapScale','Swap menu scale (%)','range',50,200,5),
 view('swapSpacing','Swap menu spacing','range',0,20,1),
}
for _,field in ipairs(M.TrinketEditorFields)do field.stableDrag=true end
local schema={title='Gear Rack',description='Manage equipment sets, swaps, and queues. Trinket Mode shows the two equipped trinkets.',
 focusSections=true,actions={{method='Unlock',label='Arrange trinkets',ownArrange=true,visible=function()return M.CanPreview()end}},sections={
 {id='trinket_mode',title='Trinket Mode',fields={
  view('trinkets','Show equipped trinkets',nil,nil,nil,nil,'Left-click to use the equipped item. Right-click opens its swap menu.'),
  {type='action',label='Bind Mode',visible=M.CanQuickBindTrinkets,action=startTrinketBind,
   tooltip='Hover an equipped trinket slot and press a key to use the item in that slot.'},
  view('readyGlow','Glow when ready'),
  view('fadeNearReady','Fade in near readiness',nil,nil,nil,nil,'Dim a trinket while its cooldown is above the configured threshold.'),
  view('readySeconds','Fade in below (seconds)','range',1,60,1),
 }},
 {id='rack_options',title='Character sheet',fields={
  editor('Equipment sets',2),editor('Equipment slots',5),editor('Item queues',4),editor('Automatic swaps',3),editor('Gear Rack options',1),
 }},
}}
schema.sections[1].fields[5].visibleWhen={key='fadeNearReady',equals=true}
schema.sections[#schema.sections+1]={id='rack_provider',title='Runtime status',visible=function()return M.runtimeMessage~=nil end,fields={
 {type='readout',label='Gear Rack',readout=function()return M.runtimeMessage or''end},
}}
if C.LinkTimerPolicy then C.LinkTimerPolicy(schema,'trinkets')end
if E.Profiles then E.Profiles.RegisterDefaults(id,defaults)end
C.RegisterModule(id,M,schema)
end
