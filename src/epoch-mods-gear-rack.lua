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
local defaults={enabled=false,bagDowngrades=true,trinkets=false,trinketOocOpacity=100,fadeNearReady=false,readySeconds=10,showText=true,
 readyGlow=true,vertical=false,size=actionSize,spacing=5,scale=1,swapSpacing=4,x=263,y=-105,
 comparisonEnabled=false,comparisonSet='',comparisonRole='general'}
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
 if s.fadeOutOfCombat~=nil then
  -- Older profiles followed the shared action-bar value. Keep the visible
  -- level once, then allow the trinkets to be configured independently.
  s.trinketOocOpacity=s.fadeOutOfCombat and math.max(10,math.min(100,tonumber(E.Settings('interface').actionBarsFadeOpacity)or 35))or 100
  s.fadeOutOfCombat=nil
 end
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
local comparisonCache,comparisonSize,comparisonContext={},0
local function invalidateComparison()
 comparisonCache,comparisonSize,comparisonContext={},0,nil
end
local comparisonLabels={
 clear_upgrade='Clear stat upgrade',mixed='Tradeoffs',downgrade='Lower role stats',
 sidegrade='No clear role gain',unknown='Uncertain',ineligible='Cannot equip',
}
local roleOrder={'general','healing','tank','physical','ranged','spell'}
local function comparisonEnabled()
 return M.config and M.config.enabled and M.config.comparisonEnabled
end
local function comparisonReference()
 local name=M.config.comparisonSet
 return type(name)=='string'and name or ''
end
local function comparisonKey(identity,worn)
 return (worn and 'w:'or 's:')..identity
end
function M.ComparisonOptions(key)
 local r=provider()
 if key=='comparisonRole'then
  local choices={}
  local roles=r and r.ComparisonRoles and r.ComparisonRoles()
  for _,value in ipairs(roleOrder)do
   if roles then choices[#choices+1]={value=value,label=roles[value].label}end
  end
  return choices
 end
 local choices={{value='',label='Currently worn'}}
 if r then
  local names={}
  for name,set in pairs(r.Data().sets)do
   if equipmentSet(name,set)then names[#names+1]=name end
  end
  table.sort(names,function(a,b)
   local lowerA,lowerB=a:lower(),b:lower()
   if lowerA==lowerB then return a<b end
   return lowerA<lowerB
  end)
  for _,name in ipairs(names)do choices[#choices+1]={value=name,label=name}end
 end
 return choices
end

local function compareItem(link,worn)
 if not comparisonEnabled()then return end
 local r=activeProvider()
 if not r or not r.CompareEquipment then return end
 local identity=r.ItemID(link)
 if type(identity)~='string'then return end
 local name=comparisonReference()
 local roles=r.ComparisonRoles()
 local role=M.config.comparisonRole
 if not roles[role]then role='general'end
 local selected=name~=''and r.Data().sets[name]
 local equipment=selected and selected.equip
 local context=comparisonContext
 if not context or context.provider~=r or context.name~=name or context.role~=role or context.equipment~=equipment then
  invalidateComparison()
  context={provider=r,name=name,role=role,equipment=equipment};comparisonContext=context
 end
 local useWorn=worn or name==''
 local ref=useWorn and 'Currently worn'or name
 local key=comparisonKey(identity,useWorn)
 local now=GetTime()
 local cached=comparisonCache[key]
 if cached and now<cached.expires then return cached.result end
 local result
 local waiting={}
 if useWorn then
  if not context.worn then context.worn=r.WornComparisonGear()end
  result=r.CompareEquipment(link,context.worn,role,waiting)
 elseif equipmentSet(name,selected)then
  result=r.CompareEquipment(link,equipment,role,waiting)
 else
  -- Check the item through the same classifier before showing a missing set
  -- message, so consumable and other irrelevant tooltips stay clean.
  if r.CompareEquipment(link,{},role,waiting)then
   result={status='unknown',reason='This saved set is unavailable. Choose a reference in Gear Rack.'}
  end
 end
 if result then result.reference,result.role=ref,roles[role].label end
 if comparisonSize>=384 then comparisonCache,comparisonSize={},0 end
 if not comparisonCache[key]then comparisonSize=comparisonSize+1 end
 comparisonCache[key]={result=result,expires=now+(result and result.status=='unknown'and 2 or 30),
  identity=identity,waiting=next(waiting)and waiting or nil}
 return result
end

-- link -> status, read-only details. A nil status means comparison is off
-- or the link has no comparable equipment slot. Only clear_upgrade warrants
-- a visual upgrade mark. The result describes the primary reference only.
function M.ItemComparisonStatus(link)
 local result=compareItem(link)
 if result then return result.status,result end
end

local tooltipComparisons=setmetatable({},{__mode='k'})
local function watchTooltip(tooltip)
 local state=tooltipComparisons[tooltip]
 if state then return state end
 state={};tooltipComparisons[tooltip]=state
 if tooltip.HookScript then
  local function clear()state.appended=nil end
  tooltip:HookScript('OnTooltipCleared',clear)
  tooltip:HookScript('OnHide',clear)
 end
 return state
end
local function appendComparisonResult(tooltip,result,compact)
 local label=comparisonLabels[result.status]
 local color=result.status=='clear_upgrade'and {.43,1,.57}or {.83,.86,.95}
 tooltip:AddLine(result.reference..' · '..result.role..' · '..label,color[1],color[2],color[3],true)
 if result.reason then tooltip:AddLine(result.reason,.86,.8,.65,true)end
 for _,path in ipairs(result.paths or {})do
  if not compact or path.status~='sidegrade'or path.stats and #path.stats>0 then
   local text=path.label..(path.against and ' vs. '..path.against or '')
   if #result.paths>1 or path.status~=result.status then text=text..' · '..comparisonLabels[path.status]end
   tooltip:AddLine(text,.92,.92,.92,true)
   for _,relevant in ipairs({true,false})do
    local stats={}
    for _,stat in ipairs(path.stats or {})do
     if stat.relevant==relevant then stats[#stats+1]=('%+.2f %s'):format(stat.value,stat.label):gsub('%.?0+ ',' ')end
    end
    if #stats>0 then
     local prefix=relevant and ''or 'Other stats: '
     tooltip:AddLine(prefix..table.concat(stats,' · '),relevant and .92 or .76,.9,.82,true)
    end
   end
   for _,note in ipairs(path.notes)do tooltip:AddLine(note,.86,.8,.65,true)end
  end
 end
end

-- Call after the tooltip's native item setter. Returns true when it
-- appended lines. It shares the tooltip's clear/hide lifecycle with the
-- automatic GameTooltip and ItemRefTooltip hooks.
function M.AppendItemComparison(tooltip,link)
 if not comparisonEnabled()or not tooltip or not tooltip.AddLine then return false end
 local state=watchTooltip(tooltip)
 if state.appended then return false end
 local status,result=M.ItemComparisonStatus(link)
 if not status then return false end
 state.appended=true
 appendComparisonResult(tooltip,result)
 if comparisonReference()~=''then
  local worn=compareItem(link,true)
  if worn then appendComparisonResult(tooltip,worn,true)end
 end
 return true
end

local function comparisonFromTooltip(tooltip,link)
 if not comparisonEnabled()then return end
 if not link and tooltip.GetItem then
  local _,tooltipLink=tooltip:GetItem()
  link=tooltipLink
 end
 M.AppendItemComparison(tooltip,link)
end
local function hookComparisonTooltip(tooltip)
 if not tooltip or not tooltip.HookScript then return end
 local state=watchTooltip(tooltip)
 if state.watching then return end
 state.watching=true
 pcall(tooltip.HookScript,tooltip,'OnTooltipSetItem',comparisonFromTooltip)
 if not hooksecurefunc then return end
 if tooltip.SetHyperlink then hooksecurefunc(tooltip,'SetHyperlink',comparisonFromTooltip)end
 if tooltip.SetBagItem then
  hooksecurefunc(tooltip,'SetBagItem',function(tip,bag,slot)
   comparisonFromTooltip(tip,GetContainerItemLink and GetContainerItemLink(bag,slot))
  end)
 end
 if tooltip.SetInventoryItem then
  hooksecurefunc(tooltip,'SetInventoryItem',function(tip,unit,slot)
   local link=GetInventoryItemLink and GetInventoryItemLink(unit,slot)
   if unit=='player'and not link and BankButtonIDToInvSlotID and GetContainerItemLink then
    local owner=tip:GetOwner()
    local name=owner and owner.GetName and owner:GetName()
    local bankSlot=name and tonumber(name:match('^BankFrameItem(%d+)$'))
    if bankSlot and BankButtonIDToInvSlotID(bankSlot)==slot then
     link=GetContainerItemLink(BANK_CONTAINER or -1,bankSlot)
    end
   end
   comparisonFromTooltip(tip,link)
  end)
 end
 local legacySources={
  SetQuestItem=GetQuestItemLink,SetQuestLogItem=GetQuestLogItemLink,SetLootItem=GetLootSlotLink,
  SetMerchantItem=GetMerchantItemLink,SetAuctionItem=GetAuctionItemLink,
 }
 for method,getLink in pairs(legacySources)do
  if tooltip[method]then
   local lookup=getLink
   hooksecurefunc(tooltip,method,function(tip,...)comparisonFromTooltip(tip,lookup(...))end)
  end
 end
end
-- A visual comparison only. Never feed these hints to selling or destruction.
local bagHints,bagHooks,bagIndex={},false,nil
local paintedBagItems=setmetatable({},{__mode='k'})
local refreshBagTooltip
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
local function copyInfo(identity)
 local mods,instance=identity:match('^(.+):([%-0-9]+)$')
 return {identity=identity,mods=mods,modified=not mods:match('^%d+:0:0:0:0:0:'),instance=instance~='0'and instance or nil}
end
local function indexGear(r)
 local saved,matching,bases={},{},{}
 for name,set in pairs(r.Data().sets)do
  if equipmentSet(name,set)then
   local seen={}
   for slot=0,19 do
    local identity=r.ItemID(set.equip[slot])
    local key=bagKey(identity)
    if key then
     local outfit=seen[key]
     if not outfit then
      outfit={name=name};seen[key]=outfit
      local sets=matching[key]or {};matching[key]=sets;sets[#sets+1]=outfit
      bases[identity:match('^%d+')]=true
     end
     outfit[#outfit+1]=copyInfo(identity)
    end
   end
  end
 end
 for key,sets in pairs(matching)do
  table.sort(sets,function(a,b)return a.name<b.name end)
  saved[key]=sets[1].name
 end
 return {provider=r,saved=saved,matching=matching,bases=bases,waiting={}}
end
local function index(r)
 if not bagIndex or bagIndex.provider~=r then bagIndex=indexGear(r)end
 return bagIndex
end
-- A single set cannot use one ring twice. Different sets can share that ring.
-- Resolve specific copies before generic slots so a generic slot cannot steal
-- the only item with the right instance ID or enchant.
local function assignCopies(copies,outfit)
 local assigned={}
 for pass=1,3 do
  for i,wanted in ipairs(outfit)do
   if not assigned[i]then
    for _,copy in ipairs(copies)do
     if copy.claim~=outfit and (pass==3 or pass==1 and wanted.instance and wanted.instance==copy.instance
      or pass==2 and wanted.modified and wanted.mods==copy.mods)then
      assigned[i],copy.claim=true,outfit
      local names=copy.names or {};copy.names=names;names[#names+1]=outfit.name
      if pass==1 or #copies<=#outfit then
       local certain=copy.certain or {};copy.certain=certain;certain[#certain+1]=outfit.name
      end
      break
     end
    end
   end
  end
 end
end
-- One lazy inventory pass per change, shared by categories, searches, badges
-- and tooltips. Equal candidates prefer worn gear, then bags, then the bank.
local function storageSize(bag)
 if bag==(BANK_CONTAINER or -1)then return NUM_BANKGENERIC_SLOTS or 28 end
 return GetContainerNumSlots(bag)or 0
end
local function matchingItem(gear,link)
 if not link or not gear.bases[link:match('item:(%d+)')]then return end
 local identity=gear.provider.ItemID(link)
 local key=bagKey(identity)
 if gear.matching[key]then return identity,key end
end
local function copiesChanged(gear,bag)
 if not (gear and gear.locations)then return false end
 if type(bag)~='number'then return true end
 if bag<0 and bag~=(BANK_CONTAINER or -1)then return false end
 -- Selling, splitting or looting unrelated stacks must not reflow the bag.
 local slots=gear.locations[bag]
 local size=storageSize(bag)
 for slot=1,size do
  local previous=slots and slots[slot]
  if matchingItem(gear,GetContainerItemLink(bag,slot))~=(previous and previous.identity)then return true end
 end
 if slots then for slot in pairs(slots)do if slot>size then return true end end end
 return false
end
local function scanCopies(gear,bank)
 local groups,locations={},{}
 local function add(link,bag,slot)
  local identity,key=matchingItem(gear,link)
  if not identity then return end
  local copy=copyInfo(identity)
  local group=groups[key]or {};groups[key]=group;group[#group+1]=copy
  if bag then
   local slots=locations[bag]or {};locations[bag]=slots;slots[slot]=copy
  end
 end
 local function scan(bag)
  for slot=1,storageSize(bag)do add(GetContainerItemLink(bag,slot),bag,slot)end
 end
 for slot=0,19 do add(GetInventoryItemLink('player',slot))end
 local last=NUM_BAG_SLOTS or 4
 for bag=0,last do scan(bag)end
 if bank then
  scan(BANK_CONTAINER or -1)
  for bag=last+1,last+(NUM_BANKBAGSLOTS or 7)do scan(bag)end
 end
 for key,copies in pairs(groups)do
  for _,outfit in ipairs(gear.matching[key])do assignCopies(copies,outfit)end
 end
 gear.locations,gear.bank=locations,bank
end
local function membership(r,link,bag,slot)
 local gear=index(r)
 local identity=r.ItemID(link)
 local key=bagKey(identity)
 if not gear.matching[key]then return end
 if not bag or not slot then return {gear.saved[key]}end
 local bank=bag==(BANK_CONTAINER or -1)or bag>(NUM_BAG_SLOTS or 4)or BankFrame and BankFrame:IsShown()
 local locations=gear.locations
 local copy=locations and locations[bag]and locations[bag][slot]
 if not copy or copy.identity~=identity or bank and not gear.bank then
  scanCopies(gear,bank)
  copy=gear.locations[bag]and gear.locations[bag][slot]
 end
 if copy and copy.identity==identity then return copy.names,copy.certain end
end
function M.BagSetName(link,bag,slot)
 local r=activeProvider()
 if not r then return end
 local names,exact=membership(r,link,bag,slot)
 local preferred=exact or names
 return preferred and preferred[1]
end
local function bagGearStatus(r,bag,slot,link)
 if not r then return end
 link=link or GetContainerItemLink(bag,slot)
 if not link then return end
 local gear=index(r)
 if not next(gear.saved)then return end
 local names,exact=membership(r,link,bag,slot)
 if names then return exact and 'used'or 'possible',names,exact end
 local base=r.BaseID(link)
 if base==0 then return 'checking' end
 if tools[base]then return 'tool'end
 local _,_,quality,_,_,class,subclass,_,loc,_,price,classID,subclassID=GetItemInfo(link)
 if not loc or not quality or not price then
  _,_,quality,_,_,class,subclass,_,loc,_,price,classID,subclassID=GetItemInfo(base)
 end
 if not loc or not quality or not price then gear.waiting[base]=true;return 'checking',nil,nil,base end
 if loc==''or loc=='INVTYPE_BAG'or loc=='INVTYPE_QUIVER'or loc=='INVTYPE_AMMO'then return end
 local unknownWeapon
 if loc=='INVTYPE_2HWEAPON'then
  local pole=isFishingPole(subclass,classID,subclassID)
  if pole then return 'tool'end
  unknownWeapon=pole==nil
 end
 if price<=0 then return 'noPrice'end
 if quality>=5 then return 'quality'end
 local bags=E.Bags
 if bags and bags.IsVendorQuestSlot and not GetContainerItemQuestInfo then return 'checking'end
 if classID==12 or class=='Quest'or bags and bags.IsVendorQuestClass and bags.IsVendorQuestClass(class,classID)
  or bags and bags.IsVendorQuestSlot and bags.IsVendorQuestSlot(bag,slot,base)then return 'quest'end
 if GetContainerItemQuestInfo and not (bags and bags.IsVendorQuestSlot)then
  local quest,questID,active=GetContainerItemQuestInfo(bag,slot)
  if C.IsClientFlag(quest)or (tonumber(questID)or 0)>0 or C.IsClientFlag(active)then return 'quest'end
 end
 local _,_,locked=GetContainerItemInfo(bag,slot)
 if C.IsClientFlag(locked)then return 'checking'end
 if unknownWeapon then
  local waiting=subclass and subclass~=''and fishingPole or base
  gear.waiting[waiting]=true
  return 'checking',nil,nil,waiting
 end
 return 'outside'
end
function M.BagItemStatus(bag,slot,link)
 return bagGearStatus(activeProvider(),bag,slot,link)
end
local function paintBagButton(frame,button,bag,r,gold,upgrade)
 local slot=button:GetID()
 local link=(gold or upgrade)and button:IsShown()and GetContainerItemLink(bag,slot)or nil
 local status,waiting
 if gold and link then
  local state,_,_,dependency=bagGearStatus(r,bag,slot,link)
  status,waiting=state,dependency
 end
 local hint=bagHints[button]
 if status=='outside'then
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
 if E.PaintGearUpgrade then E.PaintGearUpgrade(button,upgrade and link or nil)end
 local identity=upgrade and link and r.ItemID(link)
 if waiting or identity then
  local watched=paintedBagItems[button]or {}
  watched.frame,watched.bag,watched.slot,watched.identity,watched.waiting=frame,bag,slot,identity,waiting
  local cached=identity and comparisonCache[comparisonKey(identity,comparisonReference()=='')]
  watched.comparisonWaiting=cached and cached.waiting
  paintedBagItems[button]=watched
 else paintedBagItems[button]=nil end
end
local function paintBag(frame)
 if not frame or not frame:IsShown()or not frame:GetName()then return end
 local bag=frame:GetID()
 local r=bag and bag>=0 and bag<=(NUM_BAG_SLOTS or 4)and activeProvider()
 local gold=r and M.config and M.config.bagDowngrades~=false
 local upgrade=r and comparisonEnabled()
 for i=1,frame.size or 0 do
  local button=_G[frame:GetName()..'Item'..i]
  if button then paintBagButton(frame,button,bag,r,gold,upgrade)end
 end
end
function M.BagSetIndex()
 local r=activeProvider()
 if not r then return end
 local saved={}
 for key,name in pairs(index(r).saved)do saved[key]=name end
 return saved,function(link)return bagKey(r.ItemID(link))end
end
local function paintOpenBags(changedBag)
 for i=1,NUM_CONTAINER_FRAMES or 13 do
  local frame=_G['ContainerFrame'..i]
  if frame and (changedBag==nil or frame:GetID()==changedBag)then paintBag(frame)end
 end
end
local function refreshBagHints()
 bagIndex=nil
 paintOpenBags()
 if not(M.config and M.config.enabled and M.config.bagDowngrades~=false)then
  for _,hint in pairs(bagHints)do hint:Hide()end
 end
 if refreshBagTooltip then refreshBagTooltip()end
 if E.RefreshGearAdvice then E.RefreshGearAdvice()end
end
local function refreshSetViews()
 local unified=E.Bags and E.Bags.Unified
 if unified and unified.RefreshCategories then unified.RefreshCategories()end
 local search=E.Bags and E.Bags.QoL
 if search and search.RefreshStorageSearch then search.RefreshStorageSearch()end
end
local function refreshBagSets()
 invalidateComparison()
 refreshBagHints()
 refreshSetViews()
end
local readyItems,itemInfoFrame
local function itemInfoAffects(waiting,ready)
 if not waiting then return false end
 for id in pairs(waiting)do if ready[id]then return true end end
 return false
end
local function flushItemInfo()
 local ready=readyItems
 readyItems=nil
 local r=activeProvider()
 if not r then return end
 if r.InvalidateComparisonItems then r.InvalidateComparisonItems(ready)end
 local affected={}
 for key,entry in pairs(comparisonCache)do
  if itemInfoAffects(entry.waiting,ready)then
   affected[entry.identity]=true
   comparisonCache[key]=nil
   comparisonSize=comparisonSize-1
  end
 end
 local gold=M.config.bagDowngrades~=false
 local upgrade=comparisonEnabled()
 local refreshTooltip=next(affected)~=nil
 if bagIndex then
  for id in pairs(ready)do
   if bagIndex.waiting[id]then refreshTooltip=true;bagIndex.waiting[id]=nil end
  end
 end
 for button,watched in pairs(paintedBagItems)do
  if ready[watched.waiting]or affected[watched.identity]or itemInfoAffects(watched.comparisonWaiting,ready)then
   local frame,bag=watched.frame,watched.bag
   if frame:IsShown()and button:IsShown()and frame:GetID()==bag and button:GetID()==watched.slot then
    paintBagButton(frame,button,bag,r,gold,upgrade)
   end
  end
 end
 if refreshTooltip and refreshBagTooltip then refreshBagTooltip()end
 -- Other surfaces may be waiting for their very first usable link and have
 -- no cached comparison yet. Let them retry once for the entire batch.
 if upgrade and E.RefreshGearAdvice then E.RefreshGearAdvice()end
end
local function queueItemInfo(id)
 if readyItems then readyItems[id]=true;return end
 readyItems={[id]=true}
 if not itemInfoFrame then itemInfoFrame=CreateFrame('Frame')end
 local elapsed=0
 itemInfoFrame:SetScript('OnUpdate',function(self,delta)
  elapsed=elapsed+delta
  if elapsed<.1 then return end
  self:SetScript('OnUpdate',nil)
  flushItemInfo()
 end)
end
local function setupBagHints(r)
 if r and not bagHooks and hooksecurefunc then
  bagHooks=true
  if ContainerFrame_Update then hooksecurefunc('ContainerFrame_Update',paintBag)end
  if ContainerFrame_OnShow then hooksecurefunc('ContainerFrame_OnShow',paintBag)end
  hooksecurefunc(r,'SaveSet',refreshBagSets)
  hooksecurefunc(r,'DeleteSet',refreshBagSets)
 end
 for _,event in ipairs({'GET_ITEM_INFO_RECEIVED','BAG_UPDATE','PLAYERBANKSLOTS_CHANGED','PLAYERBANKBAGSLOTS_CHANGED','BANKFRAME_OPENED','BANKFRAME_CLOSED'})do
  if r and (event~='GET_ITEM_INFO_RECEIVED'or M.config.bagDowngrades~=false or comparisonEnabled())then pcall(driver.RegisterEvent,driver,event)
  else pcall(driver.UnregisterEvent,driver,event)end
 end
 refreshBagSets()
end
local bagTooltipHooked,bagSetLine,bagTooltip
local bagGearDetails={
 checking='Checking equipment',
 tool='Protected profession tool',
 noPrice='This item has no vendor value.',
 quality='High-rarity gear is protected.',
 quest='Protected quest item',
}
local function bagSetDetail(tooltip,bag,slot)
 if bagSetLine then return end
 local status,names,exact=M.BagItemStatus(bag,slot)
 local text=bagGearDetails[status]
 if status=='outside'then text='Outside saved sets · Review before selling'
 elseif status=='used'then
  text='Used by '..table.concat(exact,' and ')
  if #names>#exact then
   local confirmed,possible={},{}
   for _,name in ipairs(exact)do confirmed[name]=true end
   for _,name in ipairs(names)do if not confirmed[name]then possible[#possible+1]=name end end
   text=text..' · Also matches '..table.concat(possible,' and ')
  end
 elseif status=='possible'then
  text='Set copy for '..table.concat(names,' and ')
 end
 if not text then return end
 bagSetLine=true
 if status=='outside'then tooltip:AddLine(text,1,.82,.35,true)
 else tooltip:AddLine(text,.86,.77,.53,true)end
 tooltip:Show()
end
local function appendBagSetLine(tooltip,bag,slot)
 if type(bag)~='number'or bag>(NUM_BAG_SLOTS or 4)+(NUM_BANKBAGSLOTS or 7)then return end
 local owner=tooltip:GetOwner()
 local name=owner and owner.GetName and owner:GetName()
 if not name or owner:GetID()~=slot then return end
 if bag==(BANK_CONTAINER or -1)then
  if tonumber(name:match('^BankFrameItem(%d+)$'))~=slot then return end
 elseif bag<0 or not name:match('^ContainerFrame%d+Item%d+$')or owner:GetParent():GetID()~=bag then return end
 bagTooltip={owner=owner,slot=slot,method='SetBagItem',first=bag,second=slot}
 bagSetDetail(tooltip,bag,slot)
end
refreshBagTooltip=function()
 local detail=bagTooltip
 if not detail or not GameTooltip:IsShown()or GameTooltip:GetOwner()~=detail.owner
  or not detail.owner:IsVisible()or detail.owner:GetID()~=detail.slot then return end
 if detail.method=='SetBagItem'and detail.first>=0 and detail.owner:GetParent():GetID()~=detail.first then return end
 if detail.owner.UpdateTooltip then detail.owner:UpdateTooltip()
 else GameTooltip[detail.method](GameTooltip,detail.first,detail.second)end
end
local function hookBagSetTooltip()
 if bagTooltipHooked or not GameTooltip or not GameTooltip.SetBagItem or not hooksecurefunc then return end
 bagTooltipHooked=true
 local function clear()bagSetLine=nil;bagTooltip=nil end
 GameTooltip:HookScript('OnTooltipCleared',clear)
 GameTooltip:HookScript('OnHide',clear)
 hooksecurefunc(GameTooltip,'SetBagItem',appendBagSetLine)
 if GameTooltip.SetInventoryItem then
  hooksecurefunc(GameTooltip,'SetInventoryItem',function(tooltip,unit,inventorySlot)
   local owner=tooltip:GetOwner()
   local name=owner and owner.GetName and owner:GetName()
   local slot=name and tonumber(name:match('^BankFrameItem(%d+)$'))
   if unit=='player'and slot and BankButtonIDToInvSlotID and BankButtonIDToInvSlotID(slot)==inventorySlot then
    bagTooltip={owner=owner,slot=slot,method='SetInventoryItem',first=unit,second=inventorySlot}
    bagSetDetail(tooltip,BANK_CONTAINER or -1,slot)
   end
  end)
 end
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
local function trinketMenuOpen()
 local r=provider()
 if r and r.FlyoutState and M.live then
  local first,second=unpack(M.live.buttons)
  return r.FlyoutState(first)or r.FlyoutState(second)
 end
end
local function refreshTrinketFade()
 if M.listeningForFade then M.Refresh()end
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
  b.OnGearFlyoutChanged=refreshTrinketFade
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
local bindingHooked,bindBanner
local function trackBindMode()
 if bindingHooked then return end
 local I=E.Interface
 if not (I and I.StartQuickBind and hooksecurefunc)then return end
 bindingHooked=true
 local function watchBanner()
  local banner=StormUIQuickBinding
  if banner and banner~=bindBanner then
   bindBanner=banner
   banner:HookScript('OnHide',refreshTrinketFade)
  end
 end
 watchBanner()
 hooksecurefunc(I,'StartQuickBind',function()watchBanner();refreshTrinketFade()end)
end
local function advanceFade(frame,now)
 local t=math.min(1,(now-frame.fadeAt)/.18)
 if t==1 or E.ReducedMotion and E.ReducedMotion()then
  frame:SetAlpha(frame.fadeGoal);frame.fadeAt=nil
 else frame:SetAlpha(frame.fadeFrom+(frame.fadeGoal-frame.fadeFrom)*t*t*(3-2*t))end
end
-- Hide the secure buttons themselves at zero so transparent slots cannot
-- intercept clicks. The client restores them even during combat lockdown.
local function combatVisibility(frame,hide)
 if not frame or not RegisterStateDriver or not UnregisterStateDriver or InCombatLockdown()then return end
 if (frame.combatOnly==true)==hide then return end
 frame.combatOnly=hide
 for _,b in ipairs(frame.buttons)do
  b.hover=nil
  if hide then RegisterStateDriver(b,'visibility','[combat] show; hide')
  else UnregisterStateDriver(b,'visibility');b:Show()end
 end
end
local function refreshFade(frame,now,percent)
 -- The shared frame fades independently of each button's cooldown alpha.
 local first,second=unpack(frame.buttons)
 local binding=bindBanner and bindBanner:IsShown()
 local editing=binding or M.IsUnlocked()
 local combat=InCombatLockdown()or UnitAffectingCombat and C.IsClientFlag(UnitAffectingCombat('player'))
 local goal=1
 combatVisibility(frame,percent==0 and not editing)
 if not (combat or editing or percent>0 and (first.hover or second.hover or trinketMenuOpen()))then
  goal=percent/100
 end
 if frame.fadeGoal~=goal then
  local alpha=frame:GetAlpha()
  frame.fadeGoal,frame.fadeFrom,frame.fadeAt=goal,alpha,alpha~=goal and now or nil
 end
 if editing and frame.fadeAt then frame:SetAlpha(1);frame.fadeAt=nil
 elseif frame.fadeAt then advanceFade(frame,now)end
end
local deadline
local function tick(self)
 local now=GetTime()
 if deadline and now>=deadline then M.Refresh();return end
 if M.live.fadeAt then advanceFade(M.live,now)end
 if not deadline and not M.live.fadeAt then self:SetScript('OnUpdate',nil)end
end
local events={'BAG_UPDATE_COOLDOWN','ACTIONBAR_UPDATE_COOLDOWN'}
local setEvents={'PLAYER_EQUIPMENT_CHANGED','PLAYER_ENTERING_WORLD'}
local comparisonEvents={'PLAYER_LEVEL_UP','PLAYER_TALENT_UPDATE','ACTIVE_TALENT_GROUP_CHANGED',
 'SKILL_LINES_CHANGED','SPELLS_CHANGED','UPDATE_FACTION'}
driver=CreateFrame('Frame')
function M.Refresh(gearChanged)
 local frame,s=M.live,M.config
 local visible=not not(frame and frame:IsShown() and s and s.enabled and s.trinkets and not s.trinketsHidden and not M.previewing)
 local inventory=visible or not not(comparisonEnabled()and activeProvider())
 if M.listeningForInventory~=inventory then
  if inventory then driver:RegisterEvent('UNIT_INVENTORY_CHANGED')
  else driver:UnregisterEvent('UNIT_INVENTORY_CHANGED')end
  M.listeningForInventory=inventory
 end
 if M.listening~=visible then
  for _,event in ipairs(events)do if visible then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
  M.listening=visible
 end
 local percent=visible and math.max(0,math.min(100,tonumber(s.trinketOocOpacity)or 100))or 100
 local fade=percent<100
 if M.listeningForFade~=fade then
  M.listeningForFade=fade
  if fade then
   driver:RegisterEvent('PLAYER_REGEN_DISABLED');driver:RegisterEvent('PLAYER_REGEN_ENABLED')
  else
   driver:UnregisterEvent('PLAYER_REGEN_DISABLED')
   if not M.pending then driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
  end
 end
 if not fade then combatVisibility(frame,false)end
 if not fade and frame and frame.fadeGoal then
  frame.fadeGoal,frame.fadeAt=nil,nil
  frame:SetAlpha(1)
 end
 if not visible then
  if frame then for _,b in ipairs(frame.buttons)do b.hover=nil end end
  if driver:GetScript('OnUpdate')then driver:SetScript('OnUpdate',nil)end
  deadline=nil
  return
 end
 local now=GetTime()
 if fade then trackBindMode();refreshFade(frame,now,percent)end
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
 deadline=nextUpdate and now+nextUpdate
 local update=(deadline or frame.fadeAt)and tick or nil
 if driver:GetScript('OnUpdate')~=update then driver:SetScript('OnUpdate',update)end
end
function M.ApplySettings()
 local s=settings();M.config=s
 invalidateComparison()
 local profile,profileName=M.GetSwapProfile()
 if M.queuedSet and (M.queuedSet.profile~=profile or M.queuedSet.profileName~=profileName)then M.CancelMinimapSet()end
 if InCombatLockdown()then
  if not s.enabled then M.RefreshMinimapSet()end
  refreshBagHints()
  M.pending=true;driver:RegisterEvent('PLAYER_REGEN_ENABLED');M.Refresh();return true
 end
 M.pending=nil
 if not M.listeningForFade then driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
 local r,message
 if s.enabled then
  r,message=ensureRuntime()
  if r then
   hookBagSetTooltip()
   hookComparisonTooltip(GameTooltip)
   hookComparisonTooltip(ItemRefTooltip)
  end
 end
 M.runtimeMessage=message
 setupBagHints(r)
 local wanted=r and s.trinkets
 if wanted then
  if not M.live then M.live=create(false)end
  arrange(M.live,s)
  if not M.previewing and not s.trinketsHidden then M.live:Show()
  else
   if trinketMenuOpen()then closeMenu()end
   M.live:Hide()
  end
 elseif M.live then closeMenu();M.live:Hide()end
 if M.listeningForSets~=not not r then
  for _,event in ipairs(setEvents)do if r then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
  M.listeningForSets=not not r
 end
 local watchComparison=not not(r and comparisonEnabled())
 if M.listeningForComparison~=watchComparison then
  for _,event in ipairs(comparisonEvents)do
   if watchComparison then pcall(driver.RegisterEvent,driver,event)
   else pcall(driver.UnregisterEvent,driver,event)end
  end
  M.listeningForComparison=watchComparison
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
driver:SetScript('OnEvent',function(self,event,unit,success)
 if event=='GET_ITEM_INFO_RECEIVED'then
  local item=tonumber(unit)
  if item and success~=false and success~=0 and (comparisonEnabled()or bagIndex and bagIndex.waiting[item])then
   queueItemInfo(item)
  end
 elseif event=='BAG_UPDATE'or event=='PLAYERBANKSLOTS_CHANGED'or event=='PLAYERBANKBAGSLOTS_CHANGED'
  or event=='BANKFRAME_OPENED'or event=='BANKFRAME_CLOSED'then
  if copiesChanged(bagIndex,event=='BAG_UPDATE'and unit or nil)then
   -- A newly arrived exact match can move the badge to a different bag.
   bagIndex.locations=nil
   paintOpenBags()
   if refreshBagTooltip then refreshBagTooltip()end
   refreshSetViews()
  elseif event=='BAG_UPDATE'and type(unit)=='number'and unit>=0 and unit<=(NUM_BAG_SLOTS or 4)then
   -- Retry missing item data on clients that skip the item-info event.
   paintOpenBags(unit)
  end
 elseif event=='PLAYER_LOGIN'then self:UnregisterEvent(event);M.ApplySettings()
 elseif event=='PLAYER_REGEN_ENABLED'then
  if M.pending then M.ApplySettings()else M.Refresh()end
 elseif event=='PLAYER_REGEN_DISABLED'then
  if trinketMenuOpen()then closeMenu()end
  M.Refresh()
 elseif event=='PLAYER_EQUIPMENT_CHANGED'or event=='PLAYER_ENTERING_WORLD'then
  local r=activeProvider()
  invalidateComparison()
  if r and r.InvalidateComparisonItems and event=='PLAYER_ENTERING_WORLD'then r.InvalidateComparisonItems()end
  if not(r and r.transaction)then M.RefreshMinimapSet()end
  local hadCopies=bagIndex and bagIndex.locations
  refreshBagHints()
  if hadCopies then refreshSetViews()end
  M.Refresh(true)
 elseif event=='PLAYER_LEVEL_UP'or event=='PLAYER_TALENT_UPDATE'or event=='ACTIVE_TALENT_GROUP_CHANGED'or
  event=='SKILL_LINES_CHANGED'or event=='SPELLS_CHANGED'or event=='UPDATE_FACTION'then
  local r=activeProvider()
  if r and r.InvalidateComparisonItems then r.InvalidateComparisonItems()end
  invalidateComparison()
  refreshBagHints()
 elseif event~='UNIT_INVENTORY_CHANGED'or unit=='player'then
  if event=='UNIT_INVENTORY_CHANGED'and comparisonContext and comparisonContext.worn then
   local r=activeProvider()
   local worn=r and r.WornComparisonGear and r.WornComparisonGear()
   for slot,item in pairs(worn or {})do
    if item~=comparisonContext.worn[slot]then
     invalidateComparison();refreshBagHints();break
    end
   end
  end
  M.Refresh(event=='UNIT_INVENTORY_CHANGED')
 end
end)

local numeric={
 Alpha={min=.1,max=1,step=.05},
 MenuScale={min=.5,max=2,step=.05},
 SetMenuWrapValue={min=1,max=30,step=1},
}
function M.GetOption(path)
 if defaults[path]~=nil and path:find('^comparison')then return settings()[path]end
 if path=='trinketScale'then return M.Scale()*100 end
 local r=provider()
 if path=='swapScale'then return settings().swapScale or (r and r.Data().options.MenuScale or .85)*100 end
 local key=path:match('^native%.(%w+)$')
 if key and r then return r.Data().options[key]end
end
function M.SetOption(path,value)
 if path=='comparisonEnabled'or path=='comparisonSet'or path=='comparisonRole'then
  if path=='comparisonEnabled'then value=not not value
  else
   local found
   for _,entry in ipairs(M.ComparisonOptions(path))do if entry.value==value then found=true;break end end
   if not found then return false,'Choose a Gear Rack comparison option.'end
  end
  settings()[path]=value
  M.ApplySettings()
  return true
 end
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
local fadeField=view('trinketOocOpacity','Outside combat opacity (%)','range',0,100,1,
 '0% hides both slots until combat. At 1–99%, hover either slot to reveal both. 100% keeps them visible.')
M.TrinketEditorFields={
 view('vertical','Vertical layout'),
 view('trinketScale','Bar scale (%)','range',25,200,5,'100% matches the stock action-button size with the default icon size.'),
 view('size','Icon size','range',20,64,1),
 view('spacing','Icon spacing','range',0,20,1),
 view('swapScale','Swap menu scale (%)','range',50,200,5),
 view('swapSpacing','Swap menu spacing','range',0,20,1),
 fadeField,
}
for _,field in ipairs(M.TrinketEditorFields)do if field.type=='range'then field.stableDrag=true end end
local schema={title='Gear Rack',description='Manage equipment sets, swaps, and queues. Trinket Mode shows the two equipped trinkets.',
 focusSections=true,actions={{method='Unlock',label='Arrange trinkets',ownArrange=true,visible=function()return M.CanPreview()end}},sections={
 {id='trinket_mode',title='Trinket Mode',fields={
  view('trinkets','Show equipped trinkets',nil,nil,nil,nil,'Left-click to use the equipped item. Right-click opens its swap menu.'),
  {type='action',label='Bind Mode',visible=M.CanQuickBindTrinkets,action=startTrinketBind,
   tooltip='Hover an equipped trinket slot and press a key to use the item in that slot.'},
  view('readyGlow','Glow when ready'),
  view('fadeNearReady','Fade in near readiness',nil,nil,nil,nil,'Dim a trinket while its cooldown is above the configured threshold.'),
  view('readySeconds','Fade in below (seconds)','range',1,60,1),
  fadeField,
 }},
 {id='rack_options',title='Character sheet',fields={
  editor('Equipment sets',2),editor('Equipment slots',5),editor('Item queues',4),editor('Automatic swaps',3),editor('Gear Rack options',1),
 }},
 {id='rack_comparison',title='Item comparison',fields={
  editor('Comparison options',6),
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
