-- Storm UI Gear Rack. Inventory changes use native equipment and bag slots.
local E=EpochModsStormscion
local R={}
E.GearRackRuntime=R
local driver=CreateFrame('Frame')
R.driver=driver
local slotTypes={
 [0]='AMMO',
 [1]='HEAD',[2]='NECK',[3]='SHOULDER',[4]='BODY',[5]='CHEST',[6]='WAIST',[7]='LEGS',
 [8]='FEET',[9]='WRIST',[10]='HAND',[11]='FINGER',[12]='FINGER',[13]='TRINKET',[14]='TRINKET',
 [15]='CLOAK',[16]='WEAPON',[17]='WEAPON',[18]='RANGED',[19]='TABARD',
}
-- Wrath permits ammo and the three weapon slots to change during combat.
local combatSlots={[0]=true,[16]=true,[17]=true,[18]=true}
function R.CanSwapInCombat(slot)return combatSlots[slot]==true end
local booleanDefaults={
 AllowEmpty=true,ShowTooltips=true,AllowHidden=true,CharacterSheetMenus=true,EquipToggle=false,
 EquipOnSetPick=false,EnableQueues=true,EnableEvents=true,HideTradables=false,MenuOnShift=false,
 Notify=false,NotifyThirty=false,NotifyChatAlso=false,TinyTooltips=false,TooltipFollow=false,
 SetMenuWrap=false,
}
local numberDefaults={Alpha=1,MenuScale=.85,SetMenuWrapValue=3}
local function flag(value)return value==true or value==1 or value=='ON'end
local function safeText(value)if type(value)=='string'and #value<=160 and not value:find('[%c|]')then return value end end
local function slotNumber(slot)
 local n=tonumber(slot)
 if slotTypes[n]then return n end
end
local function itemID(item)
 if type(item)~='string'and type(item)~='number'then return end
 local payload=tostring(item):match('item:([%d:%-]+)')or tostring(item)
 if not payload:match('^%d[%d:%-]*$')or #payload>128 then return end
 local id=tonumber(payload:match('^%d+'))
 if id==0 then return 0 end
 local normalized={}
 for part in (payload..':'):gmatch('(.-):')do
  if #normalized==8 then break end
  normalized[#normalized+1]=tostring(tonumber(part)or 0)
 end
 for i=#normalized+1,8 do normalized[i]='0'end
 return table.concat(normalized,':')
end
R.ItemID=itemID
function R.BaseID(item)
 local id=itemID(item)
 return type(id)=='string'and tonumber(id:match('^%d+'))or 0
end
function R.ItemLink(item)
 return 'item:'..item..':'..(UnitLevel and UnitLevel('player')or 0)
end
local function itemInfo(item)
 local name,link,quality,_,requiredLevel,_,_,_,where,icon=GetItemInfo(item)
 return name,link,quality,where,icon,requiredLevel
end
function R.ItemInfo(item)
 local name,link,quality,where,icon,requiredLevel=itemInfo(R.ItemLink(item))
 if not name then return itemInfo(R.BaseID(item))end
 return name,link,quality,where,icon,requiredLevel
end
function R.GetID(bag,index)
 local link
 if index then link=GetContainerItemLink(bag,index)
 else link=GetInventoryItemLink('player',bag)end
 return itemID(link)or 0
end
local function setName(name)
 name=safeText(name)
 if not name then return end
 name=name:match('^%s*(.-)%s*$')
 if name~=''and name:sub(1,1)~='~'and #name<=40 then return name end
end
local function importItems(items)
 local copy={}
 if type(items)=='table'then
  for slot,item in pairs(items)do
   slot,item=slotNumber(slot),itemID(item)
   if slot and item~=nil then copy[slot]=item end
  end
 end
 return copy
end
local function importHistory(saved)
 local old=type(ItemRackUser)=='table'and ItemRackUser or {}
 local options=type(ItemRackSettings)=='table'and ItemRackSettings or {}
 for key,default in pairs(booleanDefaults)do
  local value=old[key]
  if value==nil then value=options[key]end
  if value~=nil then saved.options[key]=flag(value)else saved.options[key]=default end
 end
 for key,default in pairs(numberDefaults)do saved.options[key]=tonumber(old[key]or options[key])or default end
 for name,record in pairs(type(old.Sets)=='table'and old.Sets or {})do
  if setName(name)and type(record)=='table'then
   local equip=importItems(record.equip)
   if next(equip)then
    saved.sets[name]={equip=equip,icon=safeText(record.icon),hidden=flag(record.hide),
     noPvP=flag(record.NoBG),key=safeText(record.key)}
   end
  end
 end
 for slot,items in pairs(type(old.Queues)=='table'and old.Queues or {})do
  local n=slotNumber(slot)
  if n and type(items)=='table'then
   local queue={items={},enabled=flag(type(old.QueuesEnabled)=='table'and old.QueuesEnabled[slot])}
   for _,item in ipairs(items)do
    local id=itemID(item)
    if id==0 then break end
    if id then queue.items[#queue.items+1]=id end
   end
   if #queue.items>0 then saved.queues[n]=queue end
  end
 end
 local assignments=type(old.Events)=='table'and old.Events or {}
 local eventSets=type(assignments.Set)=='table'and assignments.Set or {}
 local enabled=type(assignments.Enabled)=='table'and assignments.Enabled or {}
 local eventTypes={Mounted='mounted',Combat='combat',Stealth='stealth',Swimming='swimming'}
 for oldName,trigger in pairs(eventTypes)do
  local selected=eventSets[oldName]
  if saved.sets[selected]then saved.rules[trigger]={set=selected,enabled=flag(enabled[oldName])}end
 end
 for item,hidden in pairs(type(old.Hidden)=='table'and old.Hidden or {})do
  local id=R.BaseID(item)
  if id>0 and flag(hidden)then saved.hidden[tostring(id)]=true end
 end
end
-- Keep legacy user text available for reference. Only the typed rules below
-- can request a swap.
local function importScriptNotes(saved)
 for name,record in pairs(type(ItemRackEvents)=='table'and ItemRackEvents or {})do
  local text=type(record)=='string'and record
   or type(record)=='table'and (record.Script or record.script)
  name=safeText(name)
  if name and type(text)=='string'and text~=''then saved.legacyScripts[name]=text end
 end
end
function R.Data()
 if type(StormUIGearRackDB)~='table'then StormUIGearRackDB={}end
 local saved=StormUIGearRackDB
 for _,key in ipairs({'sets','queues','rules','options','hidden','slotKeys','floatingSlots','customRules','legacyScripts'})do
  if type(saved[key])~='table'then saved[key]={}end
 end
 if not saved.imported then importHistory(saved);saved.imported=true end
 if not saved.scriptNotesImported then importScriptNotes(saved);saved.scriptNotesImported=true end
 for key,value in pairs(booleanDefaults)do if saved.options[key]==nil then saved.options[key]=value end end
 for key,value in pairs(numberDefaults)do if saved.options[key]==nil then saved.options[key]=value end end
 return saved
end
function R.CanFloatSlot(slot)
 slot=slotNumber(slot)
 return not not (slot and slot~=0 and slot~=13 and slot~=14)
end
function R.SetSlotButton(slot,shown)
 slot=slotNumber(slot)
 if not R.CanFloatSlot(slot)or not R.active or InCombatLockdown()then return false end
 local positions=R.Data().floatingSlots
 local layout=positions[slot]
 if type(layout)~='table'then layout={};positions[slot]=layout end
 layout.shown=not not shown
 if R.RefreshSlotButtons then R.RefreshSlotButtons()end
 return true
end
function R.IsHidden(item)return R.Data().hidden[tostring(R.BaseID(item))]==true end
function R.SetHidden(item,hidden)
 local id=R.BaseID(item)
 if id>0 then R.Data().hidden[tostring(id)]=hidden or nil end
end
local function slots()
 local found={}
 for slot=0,19 do found[slot]=R.GetID(slot)end
 return found
end
R.Worn=slots
local function carried()
 local found={}
 for bag=0,NUM_BAG_SLOTS or 4 do
  local _,family
  if GetContainerNumFreeSlots then _,family=GetContainerNumFreeSlots(bag)end
  for index=1,GetContainerNumSlots(bag)do
   local _,_,locked=GetContainerItemInfo(bag,index)
   found[#found+1]={bag=bag,index=index,id=R.GetID(bag,index),locked=flag(locked),special=family and family~=0}
  end
 end
 return found
end
local function find(id,worn,bags,target,exact,combat)
 for _,entry in ipairs(bags)do
  if not entry.locked and (entry.id==id or not exact and R.BaseID(entry.id)==R.BaseID(id))then
   if target==0 or not entry.special or worn[target]==0 then return entry end
  end
 end
 if target==0 then return end
 for slot,value in ipairs(worn)do
  if slot~=target and (not combat or combatSlots[slot])
   and (value==id or not exact and R.BaseID(value)==R.BaseID(id))then return {slot=slot,id=value}end
 end
end
local function planMoves(equip,combat,partial)
 local worn,bags,moves=slots(),carried(),{}
 local function unequip(target)
  local empty
  for _,entry in ipairs(bags)do if entry.id==0 and not entry.special and not entry.locked then empty=entry;break end end
  if not empty then return false end
  moves[#moves+1]={target=target,to=empty,expect=0,displaced=worn[target]}
  empty.id=worn[target];worn[target]=0
  return true
 end
 for target=1,19 do
  local id=equip[target]
  if id and id~=0 then
   local exact=find(id,worn,bags,target,true,combat)
   if worn[target]~=id and (exact or R.BaseID(worn[target])~=R.BaseID(id))then
    local from=exact or find(id,worn,bags,target,false,combat)
    local problem
    if not from then problem='A saved item is missing or locked.'
    elseif from.slot and from.slot<target and equip[from.slot]and equip[from.slot]~=0 then
     problem='This set needs another copy of an item.'
    -- Clear an explicitly empty off hand before replacing the main hand with a two-hander.
    elseif target==16 and equip[17]==0 and worn[17]~=0 and from.slot~=17
     and select(4,R.ItemInfo(from.id))=='INVTYPE_2HWEAPON'and not unequip(17)then
     problem='Free a bag slot before removing the off hand.'
    end
    if problem then
     if not partial then return nil,problem end
    else
     local displaced=worn[target]
     moves[#moves+1]={target=target,from=from,expect=from.id,displaced=displaced}
     worn[target]=from.id
     if from.slot then worn[from.slot]=displaced
     else
      for i,entry in ipairs(bags)do
       if entry==from then bags[i]={bag=entry.bag,index=entry.index,id=displaced,special=entry.special};break end
      end
     end
    end
   end
  end
 end
 for target=1,19 do
  if equip[target]==0 and worn[target]~=0 and not unequip(target)and not partial then
   return nil,'Free a bag slot before removing equipment.'
  end
 end
 -- Ammo selects a carried stack. Its previous selection is not displaced into a bag.
 local ammo=equip[0]
 if ammo~=nil and worn[0]~=ammo then
  local from=ammo~=0 and (find(ammo,worn,bags,0,true)or find(ammo,worn,bags,0,false))
  local problem
  if ammo~=0 and not from then problem='A saved item is missing or locked.'
  elseif from and select(4,R.ItemInfo(from.id))~='INVTYPE_AMMO'then problem='The selected item cannot be equipped as ammo.'end
  if problem then
   if not partial then return nil,problem end
  elseif not from or R.BaseID(worn[0])~=R.BaseID(ammo)then
   moves[#moves+1]={target=0,from=from,expect=from and from.id or 0,displaced=worn[0]}
  end
 end
 return moves
end
local function cursorOccupied()
 if GetCursorInfo and GetCursorInfo()then return true end
 return CursorHasItem and flag(CursorHasItem())
end
local function invLocked(slot)return IsInventoryItemLocked and flag(IsInventoryItemLocked(slot))end
local function bagLocked(source)
 local _,_,locked=GetContainerItemInfo(source.bag,source.index)
 return flag(locked)
end
local function swapProfile()
 local host=E.GearRack
 if host and host.GetSwapProfile then return host.GetSwapProfile()end
 return R
end
local bindAttempt,pendingBind
local bindPopups={EQUIP_BIND_CONFIRM='EQUIP_BIND',AUTOEQUIP_BIND_CONFIRM='AUTOEQUIP_BIND'}
local acceptHooks={}
local declinedQueueItems={}
local function findBindPopup(bind)
 local popup=StaticPopup_FindVisible and StaticPopup_FindVisible(bind.which)
 if popup and popup.data==bind.slot then return popup end
end
local function waitingForBindAnswer(bind)
 return bind and not bind.accepted and not bind.interrupted and bind.popup and findBindPopup(bind)==bind.popup
end
local function watchBindPopup(bind)
 if bind.popup then return end
 local popup=findBindPopup(bind)
 if not popup then return end
 bind.popup=popup
 local name=popup:GetName()
 local yes,no=popup.button1 or _G[name..'Button1'],popup.button2 or _G[name..'Button2']
 if yes and no then yes:SetText(YES or 'Yes');no:SetText(NO or 'No')end
end
local function onBindConfirm(which,slot)
 local attempt=bindAttempt
 local change=attempt and attempt.change
 local item=change and change.target==slot and change.expect or attempt and attempt.equip and attempt.equip[slot]
 if not item then
  if pendingBind and not pendingBind.accepted then pendingBind.interrupted=true end
  return
 end
 local dialog=StaticPopupDialogs and StaticPopupDialogs[which]
 if not (dialog and dialog.OnAccept and hooksecurefunc)then return end
 if not acceptHooks[dialog]then
  hooksecurefunc(dialog,'OnAccept',function(popup,target)
   local bind=pendingBind
   if bind and not bind.interrupted and popup==bind.popup and bind.slot==target then
    bind.accepted=true;bind.deadline=GetTime()+2
   end
  end)
  acceptHooks[dialog]=true
 end
 local before=change and change.displaced or R.GetID(slot)
 pendingBind={which=which,slot=slot,item=item,before=before,change=change,request=attempt.request,tx=attempt.tx}
 R.Schedule()
end
local function attemptEquip(change,tx,action,...)
 -- Associate the native event with this bag-to-equipment call, never a later manual equip.
 if change.from.bag then bindAttempt={change=change,request=tx.request,tx=tx}end
 action(...)
 bindAttempt=nil
 if pendingBind then watchBindPopup(pendingBind);return true end
end
local function equipBlocked()
 if not R.active or not swapProfile()then return 'Gear Rack is disabled.'end
 if pendingBind then return 'Answer the equipment binding prompt before swapping gear.'end
 if UnitIsDeadOrGhost and flag(UnitIsDeadOrGhost('player'))then return 'You cannot swap equipment while dead.','dead'end
 if cursorOccupied()or SpellIsTargeting and flag(SpellIsTargeting())then return 'Clear the cursor before swapping equipment.','cursor'end
 if not PickupInventoryItem or not PickupContainerItem then return 'Equipment swapping is unavailable.'end
end
local function canEquip()
 return not InCombatLockdown()and not equipBlocked()
end
local function moveItem(change,tx)
 local target,source=change.target,change.from
 if InCombatLockdown()and (not combatSlots[target]or source and source.slot and not combatSlots[source.slot])then return false end
 if invLocked(target)or R.GetID(target)~=change.displaced then return false end
 -- The native equip API needs a secure hardware action in combat. Never
 -- retry a blocked cursor drop from the transaction's OnUpdate callback.
 if InCombatLockdown()and EquipItemByName then return false end
 if target>=16 and target<=18 and source and source.bag and EquipItemByName then
  if bagLocked(source)or R.GetID(source.bag,source.index)~=source.id then return false end
  local link=GetContainerItemLink(source.bag,source.index)
  if not link then return false end
  attemptEquip(change,tx,EquipItemByName,link,target)
  return true
 end
 if target==0 then
  if source then
   if bagLocked(source)or R.GetID(source.bag,source.index)~=source.id then return false end
   PickupContainerItem(source.bag,source.index)
   if not cursorOccupied()then return false end
  end
  PickupInventoryItem(0)
  if cursorOccupied()and ClearCursor then ClearCursor()end
  return true
 end
 if source then
  if source.slot then
   if invLocked(source.slot)or R.GetID(source.slot)~=source.id then return false end
   PickupInventoryItem(source.slot)
  else
   if bagLocked(source)or R.GetID(source.bag,source.index)~=source.id then return false end
   PickupContainerItem(source.bag,source.index)
  end
  if not cursorOccupied()then return false end
  if CursorCanGoInSlot and not flag(CursorCanGoInSlot(target))then
   if ClearCursor then ClearCursor()end
   return false
  end
  if attemptEquip(change,tx,PickupInventoryItem,target)then return true end
  if cursorOccupied()then
   if source.slot then PickupInventoryItem(source.slot)
   else PickupContainerItem(source.bag,source.index)end
  end
 else
  local bag=change.to
  if bagLocked(bag)or R.GetID(bag.bag,bag.index)~=0 then return false end
  PickupInventoryItem(target)
  if not cursorOccupied()then return false end
  PickupContainerItem(bag.bag,bag.index)
 end
 if cursorOccupied()then
  if ClearCursor then ClearCursor()end
 end
 return true
end
function R.Paint()
 if E.GearRack and E.GearRack.RefreshMinimapSet then E.GearRack.RefreshMinimapSet()end
 if R.editor and R.editor:IsShown()and R.RefreshEditor then R.RefreshEditor()end
 if R.PaintSlotButtons then R.PaintSlotButtons()end
end
local function notify(text)if E.Print then E.Print(text)end end
local nextWork,scheduled
local weaponSwapUntil=0
local stopped='The equipment swap stopped. Check the equipped items before retrying.'
local function matchesEquip(equip,protectedOnly)
 local worn,bags=slots()
 for target,id in pairs(equip)do
  if (not protectedOnly or not combatSlots[target])and worn[target]~=id then
   if id==0 or R.BaseID(worn[target])~=R.BaseID(id)then return false end
   bags=bags or carried()
   if find(id,worn,bags,target,true)then return false end
  end
 end
 return true
end
local function setQueued(request)
 R.queuedSet=request
 if E.GearRack then E.GearRack.queuedSet=request end
 driver:UnregisterEvent('CURSOR_UPDATE')
 if E.GearRack and E.GearRack.RefreshMinimapSet then E.GearRack.RefreshMinimapSet()end
end
function R.CancelQueuedSet()
 if not R.queuedSet then return false end
 local bind=pendingBind
 if waitingForBindAnswer(bind)and bind.request==R.queuedSet then
  bind.popup:Hide()
 end
 setQueued(nil)
 return true
end
local function announceQueued(request)
 if request.announced then return end
 request.announced=true
 notify(request.name..' queued until combat ends.')
end
local function validRequest(request)
 local set=R.Data().sets[request.name]
 local profile,profileName=swapProfile()
 return set and set.equip==request.source and request.profile==profile and request.profileName==profileName
end
function R.GetEditorSet()
 local request=R.editorSetRequest
 if not request then return end
 if not validRequest(request)then R.editorSetRequest=nil;return end
 if R.IsSetEquipped(request.name)then return request.name end
 if not R.transaction and not R.queuedSet then R.editorSetRequest=nil end
end
local function completeEquip(name,old,request)
 if name~=nil then
  R.current=name or nil
  R.editorSetRequest=name and request and request.selectInEditor and request or nil
 end
 if next(old)then R.previous=old end
end
local function releaseTransaction()
 R.transaction=nil
 driver:SetScript('OnUpdate',scheduled and nextWork or nil)
end
local function finish(ok,message)
 local tx=R.transaction
 local request=tx.request
 releaseTransaction()
 if tx.combat and request then
  if R.queuedSet~=request then R.Paint();return end
  if not ok or not matchesEquip(request.equip)then
   announceQueued(request)
   R.Paint()
   return
  end
  setQueued(nil)
 end
 if ok then completeEquip(tx.name,tx.old,request)
 else notify(message or stopped)end
 R.Paint()
end
local function bindEquipped(bind,worn)
 return worn==bind.item or worn~=bind.before and R.BaseID(worn)==R.BaseID(bind.item)
end
local function returnBindCursor(bind,equipped)
 local change=bind.change
 if change and not bind.interrupted and GetCursorInfo then
  local kind,id,link=GetCursorInfo()
  local held=kind=='item'and itemID(link or id)
  local wanted=equipped and change.displaced or change.expect
  if held==wanted then
   local source=change.from
   if equipped and not bagLocked(source)and R.GetID(source.bag,source.index)==0 then
    PickupContainerItem(source.bag,source.index)
   end
   if cursorOccupied()and ClearCursor then ClearCursor()end
  end
 end
end
local function settleBind()
 local bind=pendingBind
 if not bind then return end
 if not bind.interrupted then watchBindPopup(bind)end
 if waitingForBindAnswer(bind)then return true end
 local worn=R.GetID(bind.slot)
 local expected=bindEquipped(bind,worn)
 if bind.accepted and not expected and GetTime()<bind.deadline then return true end
 pendingBind=nil
 returnBindCursor(bind,bind.accepted and expected)
 if bind.accepted and expected then
  if bind.tx then bind.tx.deadline=GetTime()+2
  elseif R.queuedSet==bind.request then bind.request.checkGear=true end
  return
 end
 if bind.change and not bind.accepted then
  -- Bag and cooldown events can revisit a queue while the same item is still cooling.
  local declined=declinedQueueItems[bind.slot]
  if not declined or declined.worn~=worn then
   declined={worn=worn,items={}};declinedQueueItems[bind.slot]=declined
  end
  declined.items[bind.item]=true
 end
 scheduled=false
 if R.queuedSet and R.queuedSet==bind.request then setQueued(nil)end
 local message=bind.accepted and stopped or 'Equipment swap canceled.'
 if bind.tx and R.transaction==bind.tx then finish(false,message)
 else notify(message);R.Paint()end
end
local function pauseForCombat(tx)
 -- Replan from current inventory once combat ends, keeping the original undo gear.
 if not R.queuedSet and validRequest(tx.request)then
  setQueued(tx.request)
  announceQueued(tx.request)
 end
 releaseTransaction()
 R.Paint()
end
local function recordMove(tx,change,worn)
 if worn~=change.displaced then tx.old[change.target]=tx.old[change.target]or change.displaced end
 local source=change.from
 if source and source.slot and R.GetID(source.slot)~=source.id then
  tx.old[source.slot]=tx.old[source.slot]or source.id
 end
 if tx.offhand and R.GetID(17)~=tx.offhand then tx.old[17]=tx.old[17]or tx.offhand end
end
local function reconcile(tx,target)
 if matchesEquip(tx.equip)then finish(true);return end
 if tx.request and not tx.combat and InCombatLockdown()then pauseForCombat(tx);return end
 local blocked=equipBlocked()
 if blocked then finish(false,blocked);return end
 if not tx.replanned then
  tx.replanned=true
  local combat=tx.combat and InCombatLockdown()
  local moves,message=planMoves(tx.equip,combat,combat and tx.request)
  if not moves then finish(false,message);return end
  if #moves>0 then
   tx.moves,tx.index,tx.lockDeadline=moves,1,nil
   return
  end
 end
 if target then
  local key=tostring(tx.name)..':'..target
  if R.lastFailure==key and GetTime()<(R.retryAfter or 0)then
   releaseTransaction();R.Paint();return
  end
  R.lastFailure,R.retryAfter=key,GetTime()+5
 end
 finish(false,target and ('Gear Rack could not confirm the swap in equipment slot '..target..'.'))
end
local function step()
 local tx=R.transaction
 if not tx then return end
 local reconcileTarget
 if tx.wait then
  local change=tx.wait
  local worn=R.GetID(change.target)
  local confirmed=worn==change.expect
  local updated=worn~=change.displaced and worn~=0 and R.BaseID(worn)==R.BaseID(change.expect)
   and not invLocked(change.target)
  if confirmed or updated or GetTime()>=tx.deadline then
   recordMove(tx,change,worn)
   if (confirmed or updated)and tx.combat and InCombatLockdown()and change.target~=0 and change.expect~=0 then
    -- The 3.3.5 weapon switch recovery is 1s for rogues and 1.5s otherwise.
    local class=UnitClass and select(2,UnitClass('player'))
    weaponSwapUntil=GetTime()+(class=='ROGUE'and 1 or 1.5)
   end
   tx.wait=nil
   if not confirmed then reconcileTarget=change.target end
  else return end
 end
 if tx.request and (not validRequest(tx.request)or tx.combat and R.queuedSet~=tx.request)then
  if R.queuedSet==tx.request then setQueued(nil)end
  releaseTransaction()
  R.Paint()
  return
 end
 if reconcileTarget then reconcile(tx,reconcileTarget);return end
 local change=tx.moves[tx.index]
 if not change then reconcile(tx);return end
 if InCombatLockdown()and not tx.combat and tx.request then
  pauseForCombat(tx)
  return
 end
 local blocked=equipBlocked()
 if blocked or InCombatLockdown()and not tx.combat then finish(false,blocked);return end
 if tx.combat and InCombatLockdown()and change.target~=0 and change.expect~=0 and GetTime()<weaponSwapUntil then return end
 local bag=change.to or change.from and change.from.bag and change.from
 local sourceSlot=change.from and change.from.slot
 if invLocked(change.target)or sourceSlot and invLocked(sourceSlot)or bag and bagLocked(bag)then
  tx.lockDeadline=tx.lockDeadline or GetTime()+2
  if GetTime()>=tx.lockDeadline then reconcile(tx,change.target)end
  return
 end
 tx.lockDeadline=nil
 tx.index=tx.index+1
 tx.wait=change;tx.deadline=GetTime()+2
 tx.offhand=change.target==16 and R.GetID(17)
 if not moveItem(change,tx)then
  tx.wait=nil
  reconcile(tx,change.target)
 end
end
local function startEquip(equip,name,combat,request)
 if R.transaction then return false,'An equipment swap is already in progress.'end
 local blocked=equipBlocked()
 if blocked then return false,blocked end
 local moves,message=planMoves(equip,combat,combat and request)
 if not moves then return false,message end
 R.transaction={moves=moves,index=1,equip=equip,old=request and request.old or {},name=name,combat=combat,request=request}
 driver:SetScript('OnUpdate',nextWork)
 step()
 return true
end
function R.Equip(equip,name)
 equip=importItems(equip)
 local combat=InCombatLockdown()
 if combat then
  for slot in pairs(equip)do
   if not combatSlots[slot]then return false end
  end
 end
 if equipBlocked()or R.transaction then return false end
 local ok,message=startEquip(equip,name,combat)
 if not ok then notify(message)end
 return ok
end
function R.IsSetEquipped(name)
 local set=R.Data().sets[name]
 return not not (set and next(set.equip)and matchesEquip(set.equip))
end
local function pvpRestricted(set)
 if not set.noPvP or not IsInInstance then return false end
 local _,kind=IsInInstance()
 return kind=='arena'or kind=='pvp'
end
local function startCombatSet(request)
 request.tryCombat=nil
 if EquipItemByName then
  -- Secure binding executes between PreClick and PostClick. Observe the
  -- result on equipment events, never issue protected calls from Lua.
  if not matchesEquip(request.equip,true)then announceQueued(request)end
  R.Schedule()
  return
 end
 local equip={}
 for slot,id in pairs(request.equip)do if combatSlots[slot]then equip[slot]=id end end
 if matchesEquip(request.equip)then
  if not startEquip(equip,request.resultName,true,request)then R.CancelQueuedSet()end
  return
 end
 if matchesEquip(equip)or not startEquip(equip,request.resultName,true,request)
  or not matchesEquip(request.equip,true)then announceQueued(request)end
end
function R.EquipSet(name,automatic,selectInEditor)
 if pendingBind then return false end
 local saved=R.Data()
 local set=saved.sets[name]
 if not set then return false end
 if automatic then
  if not canEquip()or R.queuedSet or pvpRestricted(set)then return false end
  return R.Equip(set.equip,name)
 end
 local profile,profileName=swapProfile()
 if not R.active or not profile then notify('Gear Rack is disabled.');return false end
 local queued=R.queuedSet
 if queued and queued.name==name and validRequest(queued)then
  if selectInEditor then queued.selectInEditor=true end
  return true
 end
 local running=R.transaction and R.transaction.request
 if running and running.name==name and validRequest(running)then
  if selectInEditor then running.selectInEditor=true end
  return true
 end
 local equip,resultName=importItems(set.equip),name
 if saved.options.EquipToggle and R.current==name and R.previous and R.IsSetEquipped(name)then
  equip,resultName=importItems(R.previous),false
 end
 local request={name=name,source=set.equip,equip=equip,resultName=resultName,profile=profile,profileName=profileName,old={},selectInEditor=selectInEditor,
  previousSet=E.GearRack and E.GearRack.minimapSet}
 if InCombatLockdown()then
  if EquipItemByName then request.before=slots();request.checkGear=true end
  setQueued(request)
  if R.transaction then
   request.tryCombat=true
   if not matchesEquip(request.equip,true)then announceQueued(request)end
   R.Schedule()
  else startCombatSet(request)end
  return true
 end
 if queued and R.transaction then
  request.ready=true
  setQueued(request)
  R.Schedule()
  return true
 end
 R.CancelQueuedSet()
 local ok,message=startEquip(equip,resultName,false,request)
 if not ok then notify(message)end
 return ok
end
function R.UnequipSet(name)
 local set=R.Data().sets[name]
 local remove={}
 if set then
  for slot,item in pairs(set.equip)do if item~=0 and R.GetID(slot)==item then remove[slot]=0 end end
 end
 if not next(remove)then return false,'None of this set’s items are equipped.'end
 return R.Equip(remove,false)
end
function R.SaveSet(name,items,icon)
 name=setName(name)
 local equip=importItems(items)
 if not name or not next(equip)then return false end
 local sets=R.Data().sets
 local before=sets[name]or{}
 if R.queuedSet and R.queuedSet.name==name then R.CancelQueuedSet()end
 before.equip,before.icon=equip,safeText(icon)
 sets[name]=before
 R.RefreshBindings()
 R.Paint()
 return true
end
function R.DeleteSet(name)
 local saved=R.Data()
 if not saved.sets[name]then return end
 if R.queuedSet and R.queuedSet.name==name then R.CancelQueuedSet()end
 saved.sets[name]=nil
 for trigger,rule in pairs(saved.rules)do if rule.set==name then saved.rules[trigger]=nil end end
 for index=#saved.customRules,1,-1 do
  if saved.customRules[index].set==name then R.DeleteCustomRule(index)end
 end
 R.RefreshBindings()
 R.Paint()
end
local cannotDualWield={DRUID=true,MAGE=true,PALADIN=true,PRIEST=true,WARLOCK=true}
local function wieldingCapabilities(strict)
 local class=UnitClass and select(2,UnitClass('player'))
 local dualWield
 if CanDualWield then dualWield=flag(CanDualWield())
 elseif strict and IsSpellKnown then dualWield=flag(IsSpellKnown(674))
 else
  if not strict or cannotDualWield[class]then dualWield=not cannotDualWield[class]end
 end
 local titanGrip
 if CanTitanGrip then titanGrip=flag(CanTitanGrip())
 elseif IsSpellKnown then titanGrip=flag(IsSpellKnown(46917))
 elseif strict and class and class~='WARRIOR'then titanGrip=false end
 return dualWield,titanGrip
end
local function fits(slot,equip,dualWield,titanGrip)
 local kind=slotTypes[slot]
 if not kind then return false end
 if kind=='WEAPON'then
  if slot==16 then return equip=='INVTYPE_WEAPON'or equip=='INVTYPE_2HWEAPON'or equip=='INVTYPE_WEAPONMAINHAND'end
  if equip=='INVTYPE_WEAPON'or equip=='INVTYPE_WEAPONOFFHAND'then return dualWield end
  if equip=='INVTYPE_2HWEAPON'then return dualWield and titanGrip end
  return equip=='INVTYPE_SHIELD'or equip=='INVTYPE_HOLDABLE'
 end
 if kind=='RANGED'then return equip=='INVTYPE_RANGED'or equip=='INVTYPE_RANGEDRIGHT'or equip=='INVTYPE_THROWN'or equip=='INVTYPE_RELIC'end
 return equip=='INVTYPE_'..kind or kind=='CHEST'and equip=='INVTYPE_ROBE'
end
local function equipRestriction(id,requiredLevel,source)
 local level=UnitLevel and UnitLevel('player')
 if level and requiredLevel and level<requiredLevel then return 'Requires level '..requiredLevel..'.'end
 if source and C_PlayerInfo and C_PlayerInfo.CanUseItem then
  local usable=C_PlayerInfo.CanUseItem(R.BaseID(id))
  if (source=='bag'or usable~=nil)and not flag(usable)then
   return 'The client reports that your character cannot equip this item.'
  end
 end
end

local titanTypes={[1]=true,[5]=true,[8]=true,['Two-Handed Axes']=true,['Two-Handed Maces']=true,['Two-Handed Swords']=true}
local function titanWeapon(item)
 local kind=item.subclassID or item.subclass
 if kind and kind~=''then
  if titanTypes[kind]then return true end
  if type(kind)=='number'or kind=='Staff'or kind=='Staves'or kind=='Polearms'or kind=='Fishing Poles'then return false end
  if GetItemSubClassInfo then
   for _,id in ipairs({1,5,8})do if kind==GetItemSubClassInfo(2,id)then return true end end
  end
 end
end

-- Comparison and the swap menu share the same inventory-type, proficiency,
-- dual wield and level checks. The comparison can also inspect native tooltip
-- restrictions because its links need not exist in the player's bags.
function R.ComparisonSlots(item)
 local dual,titan=wieldingCapabilities(true)
 local titanType=titan and titanWeapon(item)
 local allowed={}
 for slot=1,18 do
  if slot~=4 and fits(slot,item.where,dual,titanType)then allowed[#allowed+1]=slot end
 end
 local reason=item.restriction or equipRestriction(item.id,item.requiredLevel,'link')
 if #allowed==0 and item.where=='INVTYPE_WEAPONOFFHAND'and dual==false then
  reason=reason or 'Requires Dual Wield for the off hand.'
 end
 local uncertain=(item.where=='INVTYPE_WEAPONOFFHAND'or item.where=='INVTYPE_WEAPON')and dual==nil
 return allowed,reason,uncertain
end

-- A two-handed main hand consumes the off hand unless Titan Grip permits
-- the combination. Staves and polearms never qualify.
function R.ComparisonWeaponPair(main,off)
 if not off then return true end
 local dual,titan=wieldingCapabilities(true)
 if off.where=='INVTYPE_WEAPON'or off.where=='INVTYPE_WEAPONOFFHAND'or off.where=='INVTYPE_2HWEAPON'then
  if dual==nil then return nil,'Dual Wield for the off hand could not be verified.'end
  if not dual then return false,'The reference off-hand weapon requires Dual Wield.'end
 elseif not fits(17,off.where,dual,titan)then
  return false,'The reference item does not fit the off hand.'
 end
 if not main then return off.where~='INVTYPE_2HWEAPON' end
 if main.where~='INVTYPE_2HWEAPON'and off.where~='INVTYPE_2HWEAPON'then return true end
 if dual==false or titan==false then return false end
 local a,b=true,true
 if main.where=='INVTYPE_2HWEAPON'then a=titanWeapon(main)end
 if off.where=='INVTYPE_2HWEAPON'then b=titanWeapon(off)end
 if a==false or b==false then return false end
 if not dual or not titan or a==nil or b==nil then return nil end
 return true
end

do
local cache,cacheSize,scanner={},0
local cacheLimit=384
local slots={[1]='Head',[2]='Neck',[3]='Shoulders',[5]='Chest',[6]='Waist',[7]='Legs',
 [8]='Feet',[9]='Wrists',[10]='Hands',[11]='Ring 1',[12]='Ring 2',[13]='Trinket 1',[14]='Trinket 2',
 [15]='Back',[16]='Main hand',[17]='Off hand',[18]='Ranged'}
local roles={
 general={label='Any role'},
 healing={label='Healing'},
 tank={label='Tank'},
 physical={label='Melee DPS'},
 ranged={label='Ranged DPS'},
 spell={label='Spell DPS'},
}
local groups={
 all={healing=true,tank=true,physical=true,ranged=true,spell=true},
 casters={healing=true,spell=true},
 damage={physical=true,ranged=true,spell=true},
 melee={tank=true,physical=true},
 weaponDamage={physical=true,ranged=true},
}
local definitions,statByKey={},{}
local function stat(key,label,role,...)
 local entry={key=key,label=label,roles=groups[role]or {[role]=true}}
 definitions[#definitions+1]=entry
 statByKey[key]=entry
 for i=1,select('#',...)do statByKey[select(i,...)]=entry end
end
stat('ITEM_MOD_STRENGTH_SHORT','Strength','physical')
stat('ITEM_MOD_AGILITY_SHORT','Agility','weaponDamage')
stat('ITEM_MOD_STAMINA_SHORT','Stamina','tank')
stat('ITEM_MOD_INTELLECT_SHORT','Intellect','casters')
stat('ITEM_MOD_SPIRIT_SHORT','Spirit','healing')
stat('ITEM_MOD_HEALTH_SHORT','Health','tank')
stat('ITEM_MOD_MANA_SHORT','Mana','casters')
stat('RESISTANCE0_NAME','Armor','tank','ITEM_MOD_ARMOR_SHORT')
stat('ITEM_MOD_DEFENSE_SKILL_RATING_SHORT','Defense rating','tank')
stat('ITEM_MOD_DODGE_RATING_SHORT','Dodge rating','tank')
stat('ITEM_MOD_PARRY_RATING_SHORT','Parry rating','tank')
stat('ITEM_MOD_BLOCK_RATING_SHORT','Block rating','tank')
stat('ITEM_MOD_BLOCK_VALUE_SHORT','Block value','tank','SHIELD_BLOCK_TEMPLATE')
stat('ITEM_MOD_RESILIENCE_RATING_SHORT','Resilience','pvp')
stat('ITEM_MOD_ATTACK_POWER_SHORT','Attack power','weaponDamage')
stat('ITEM_MOD_RANGED_ATTACK_POWER_SHORT','Ranged attack power','ranged')
stat('ITEM_MOD_FERAL_ATTACK_POWER_SHORT','Feral attack power','feral')
stat('ITEM_MOD_EXPERTISE_RATING_SHORT','Expertise rating','physical')
stat('ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT','Armor penetration','weaponDamage')
stat('ITEM_MOD_HIT_RATING_SHORT','Hit rating','damage')
stat('ITEM_MOD_HIT_MELEE_RATING_SHORT','Melee hit rating','physical')
stat('ITEM_MOD_HIT_RANGED_RATING_SHORT','Ranged hit rating','ranged')
stat('ITEM_MOD_HIT_SPELL_RATING_SHORT','Spell hit rating','spell')
stat('ITEM_MOD_CRIT_RATING_SHORT','Critical strike rating','all')
stat('ITEM_MOD_CRIT_MELEE_RATING_SHORT','Melee critical strike rating','physical')
stat('ITEM_MOD_CRIT_RANGED_RATING_SHORT','Ranged critical strike rating','ranged')
stat('ITEM_MOD_CRIT_SPELL_RATING_SHORT','Spell critical strike rating','casters')
stat('ITEM_MOD_HASTE_RATING_SHORT','Haste rating','all')
stat('ITEM_MOD_HASTE_MELEE_RATING_SHORT','Melee haste rating','physical')
stat('ITEM_MOD_HASTE_RANGED_RATING_SHORT','Ranged haste rating','ranged')
stat('ITEM_MOD_HASTE_SPELL_RATING_SHORT','Spell haste rating','casters')
stat('ITEM_MOD_SPELL_POWER_SHORT','Spell power','casters')
stat('ITEM_MOD_SPELL_DAMAGE_DONE_SHORT','Spell damage','spell')
stat('ITEM_MOD_SPELL_HEALING_DONE_SHORT','Healing power','healing')
stat('ITEM_MOD_MANA_REGENERATION_SHORT','Mana per 5 sec','healing','ITEM_MOD_POWER_REGEN0_SHORT')
stat('ITEM_MOD_SPELL_PENETRATION_SHORT','Spell penetration','pvp')
stat('WEAPON_DPS_16','Main hand weapon DPS','melee')
stat('WEAPON_DPS_17','Off hand weapon DPS','melee')
stat('WEAPON_DPS_18','Ranged weapon DPS','ranged')
for school=1,6 do stat('RESISTANCE'..school..'_NAME','Magic resistance','resistance')end

local strengthClasses={WARRIOR=true,PALADIN=true,DEATHKNIGHT=true,DRUID=true}
local shieldClasses={WARRIOR=true,PALADIN=true,SHAMAN=true}
local function conditional(key,class)
 return key:find('_RATING_SHORT$')~=nil or key=='ITEM_MOD_SPIRIT_SHORT'or
  key=='ITEM_MOD_STRENGTH_SHORT'and not strengthClasses[class]or
  key=='ITEM_MOD_BLOCK_VALUE_SHORT'and not shieldClasses[class]
end

function R.ComparisonRoles()return roles end

local function clean(text)
 return text and text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):match('^%s*(.-)%s*$')
end
local function starts(text,prefix)
 return type(prefix)=='string'and prefix~=''and text:sub(1,#prefix)==prefix
end
local function prefix(format)
 return type(format)=='string'and format:match('^([^%%]+)')
end
-- Clients supply localized printf templates. The fallback only applies to
-- lines that match the full English format.
local function readNumber(text,format,fallback)
 local function read(template)
  if type(template)~='string'then return end
  local a,b=template:find('%%[%d%.]*[dfs]')
  if not a then return end
  local head,tail=template:sub(1,a-1),template:sub(b+1)
  if not starts(text,head)and head~=''or tail~=''and text:sub(-#tail)~=tail then return end
  local number=text:sub(#head+1,#text-#tail):match('^%s*(%d+[%.,]?%d*)%s*$')
  return number and tonumber((number:gsub(',','.')))
 end
 return read(format)or read(fallback)
end
local function plainRating(text,stats)
 for key,value in pairs(stats)do
  local entry=statByKey[key]
  if entry then
   local description=_G[key:gsub('_SHORT$','')]
   if type(value)=='number'and readNumber(text,description)==value then return true end
   local subject,amount=text:match('^Increases (.-) by (%d+)%.$')
   if not subject then subject,amount=text:match('^Improves (.-) by (%d+)%.$')end
   if subject and tonumber(amount)==value and subject:gsub('^your ',''):lower()==entry.label:lower()then return true end
  end
 end
end
local function inspectTooltip(tip,item,stats)
 local title=_G[tip:GetName()..'TextLeft1']
 local titleText=title and clean(title:GetText())
 if not titleText or titleText==''or titleText==RETRIEVING_ITEM_INFO then return end
 local setSection
 item.inspected=true
 for i=2,tip:NumLines()do
  local line=_G[tip:GetName()..'TextLeft'..i]
  local right=_G[tip:GetName()..'TextRight'..i]
  local text=line and clean(line:GetText())
  local rightText=right and clean(right:GetText())
  if rightText then
   item.speed=item.speed or readNumber(rightText,ITEM_SPEED,(SPEED or 'Speed')..' %s')
    or (rightText:match('^%d+[.,]%d+$')and tonumber((rightText:gsub(',','.'))))
  end
  if text and text~=''then
   local r,g,b=line:GetTextColor()
   local set=text:match('^(.-)%s*%(%d+/%d+%)$')
   local unique=prefix(ITEM_UNIQUE_EQUIPPABLE)or 'Unique-Equipped'
   local equip=ITEM_SPELL_TRIGGER_ONEQUIP or 'Equip:'
   local use=ITEM_SPELL_TRIGGER_ONUSE or 'Use:'
   local proc=ITEM_SPELL_TRIGGER_ONPROC or 'Chance on hit:'
   local dps=readNumber(text,DPS_TEMPLATE,'(%.1f damage per second)')
   local armor=readNumber(text,'%d '..(RESISTANCE0_NAME or 'Armor'))
   local block=readNumber(text,SHIELD_BLOCK_TEMPLATE,'%d Block')
   local pieces,bonus=text:match('^%((%d+)%)%s*(.+)$')
   local setBonus=prefix(ITEM_SET_BONUS)or 'Set: '
   if rightText and item.speed then
    item.damageType=item.damageType or text:match('^%d+%s*%-%s*%d+%s+(.+)$')or text:match('^%d+%s+(.+)$')
   end
   if set and set~=''then item.set=set;setSection=true
   elseif dps then item.dps=dps
   elseif armor then item.armor=armor
   elseif block then item.block=block
   elseif setSection and pieces and starts(bonus,setBonus)then
    item.bonuses=item.bonuses or {}
    item.bonuses[tonumber(pieces)]=bonus:sub(#setBonus+1)
   elseif starts(text,unique)or starts(text,prefix(ITEM_LIMIT_CATEGORY_MULTIPLE))or starts(text,'Unique-Equipped')then
    local group,limit=text:match(':%s*(.-)%s*%((%d+)%)$')
    item.unique=group or (text==unique or text=='Unique-Equipped')and item.base
    item.uniqueLimit=tonumber(limit)or 1
    if not item.unique then item.unknownUnique=true end
   elseif starts(text,prefix(ITEM_SOCKET_BONUS))or starts(text,'Socket Bonus:')or text:find(' Socket$')or
    text==EMPTY_SOCKET_RED or text==EMPTY_SOCKET_BLUE or text==EMPTY_SOCKET_YELLOW or text==EMPTY_SOCKET_META or
    text==EMPTY_SOCKET_PRISMATIC or text==EMPTY_SOCKET_COGWHEEL or text==EMPTY_SOCKET_HYDRAULIC then
    item.sockets=true
   elseif starts(text,use)or starts(text,proc)then
    item.effect=item.effect or text
   elseif starts(text,equip)then
    if not plainRating(text:sub(#equip+1):match('^%s*(.*)'),stats)then item.effect=item.effect or text end
   elseif r and g and b and r>.75 and g<.42 and b<.42 then
    local requirement=starts(text,prefix(ITEM_MIN_LEVEL))or starts(text,prefix(ITEM_MIN_SKILL))or
     starts(text,prefix(ITEM_CLASSES_ALLOWED))or starts(text,prefix(ITEM_RACES_ALLOWED))or
     starts(text,prefix(ITEM_REQ_SKILL))or starts(text,'Requires ')or starts(text,'Classes:')or starts(text,'Races:')
    if requirement then item.restriction=item.restriction or text
    elseif not setSection then item.restrictionsUncertain=true end
   elseif not setSection and r and g and b and g>.7 and r<.4 and b<.4 and not text:match('^%+%d')then
    item.effect=item.effect or text
   end
   -- The armor/weapon proficiency is sometimes a red right-hand label.
   if rightText and right and right.GetTextColor then
    local rr,gg,bb=right:GetTextColor()
    if rr and gg and bb and rr>.75 and gg<.42 and bb<.42 then
     item.restriction=item.restriction or ('Requires proficiency: '..rightText..'.')
    end
   end
  end
 end
end
local function inspect(item,stats)
 if not scanner then
  local tip=CreateFrame('GameTooltip','StormUIGearRackComparisonScan',UIParent,'GameTooltipTemplate')
  if tip.SetHyperlink and tip.NumLines and tip.ClearLines and tip.SetOwner then scanner=tip else scanner=false end
 end
 if not scanner then return end
 scanner:SetOwner(UIParent,'ANCHOR_NONE')
 scanner:ClearLines()
 if pcall(scanner.SetHyperlink,scanner,item.link)then inspectTooltip(scanner,item,stats)end
 scanner:Hide()
end

local function getDetails(link,now)
 local id=R.ItemID(link)
 if not id or id==0 then return end
 local entry=cache[id]
 if entry and (not entry.retry or now<entry.retry)then return entry end
 if cacheSize>=cacheLimit then cache,cacheSize={},0 end
 local base=R.BaseID(id)
 local exact=R.ItemLink(id)
 local function info(query)
  local name,_,_,_,requiredLevel,_,subclass,_,where,_,_,_,subclassID=GetItemInfo(query)
  return name,where,requiredLevel,subclass,subclassID
 end
 local name,where,level,subclass,subclassID=info(exact)
 if not name or where==nil then name,where,level,subclass,subclassID=info(base)end
 local item={id=id,base=base,link=exact,name=name,where=where,requiredLevel=level,subclass=subclass,subclassID=subclassID}
 local _,enchant,g1,g2,g3,g4,suffix,instance=id:match('^(%d+):([%-0-9]+):([%-0-9]+):([%-0-9]+):([%-0-9]+):([%-0-9]+):([%-0-9]+):([%-0-9]+)$')
 item.enchant=tonumber(enchant)or 0
 item.gems=table.concat({g1 or '0',g2 or '0',g3 or '0',g4 or '0'},':')
 item.suffix=tonumber(suffix)or 0
 item.instance=tonumber(instance)or 0
 if name and where and where~=''then
  local getStats=GetItemStats or C_Item and C_Item.GetItemStats
  local stats
  if getStats then
   local ok,reported=pcall(getStats,exact)
   if ok and type(reported)=='table'then stats=reported end
  end
  if type(stats)~='table'then stats=nil end
  item.stats=stats
  inspect(item,stats or {})
  if not item.dps and stats and type(stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT)=='number'then
   item.dps=stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
  end
  if GetItemSpell then item.effect=item.effect or GetItemSpell(base)end
 end
 if not name or where==nil or where~=''and (not item.stats or not item.inspected)then item.retry=now+2 end
 if not cache[id]then cacheSize=cacheSize+1 end
 cache[id]=item
 return item
end

function R.InvalidateComparisonItems(ready)
 if not ready then cache,cacheSize={},0;return end
 for id,item in pairs(cache)do
  if ready[item.base]and item.retry then cache[id]=nil;cacheSize=cacheSize-1 end
 end
end

function R.WornComparisonGear()
 local worn={}
 for slot in pairs(slots)do worn[slot]=R.GetID(slot)end
 return worn
end

local function weapon(item)
 local where=item and item.where
 return where and (where:find('^INVTYPE_WEAPON')or where=='INVTYPE_2HWEAPON'or
  where=='INVTYPE_RANGED'or where=='INVTYPE_RANGEDRIGHT'or where=='INVTYPE_THROWN')
end
local function sameItem(a,b)
 return a and b and a.id==b.id
end
local function sameCopy(item,id)
 return item.instance~=0 and item.base==R.BaseID(id)and item.instance==tonumber(id:match(':([%-0-9]+)$'))
end
local function usesTitanGrip(main,off)
 return not not(main and off and (main.where=='INVTYPE_2HWEAPON'or off.where=='INVTYPE_2HWEAPON'))
end
local function addStats(delta,item,slot,sign)
 if not item then return end
 for key,value in pairs(item.stats or {})do
  if type(key)=='string'and key~='ITEM_MOD_DAMAGE_PER_SECOND_SHORT'and
   not key:find('^EMPTY_SOCKET_')and type(value)=='number'and value==value and math.abs(value)<1e6 then
   local entry=statByKey[key]
   local statKey=entry and entry.key or key
   delta[statKey]=(delta[statKey]or 0)+sign*value
  end
 end
 local stats=item.stats or {}
 if item.armor and not stats.RESISTANCE0_NAME and not stats.ITEM_MOD_ARMOR_SHORT then
  delta.RESISTANCE0_NAME=(delta.RESISTANCE0_NAME or 0)+sign*item.armor
 end
 if item.block and not stats.ITEM_MOD_BLOCK_VALUE_SHORT and not stats.SHIELD_BLOCK_TEMPLATE then
  local key='ITEM_MOD_BLOCK_VALUE_SHORT'
  delta[key]=(delta[key]or 0)+sign*item.block
 end
 if weapon(item)and item.dps and slot>=16 then
  local key='WEAPON_DPS_'..slot
  delta[key]=(delta[key]or 0)+sign*item.dps
 end
end
local function readableStat(key)
 local label=_G[key]
 if type(label)=='string'and not label:find('%%')then return label end
 return statByKey[key]and statByKey[key].label or key:gsub('^ITEM_MOD_',''):gsub('_SHORT$',''):gsub('_',' '):lower()
end
local function changes(delta,role)
 local out,relevantUp,relevantDown,otherUp,otherDown,unconditionalUp={}
 local class=UnitClass and select(2,UnitClass('player'))
 local function entry(key)
  local value=delta[key]
  if not value or math.abs(value)<.00001 then return end
  local relevant=statByKey[key]and statByKey[key].roles[role]or false
  out[#out+1]={label=readableStat(key),value=value,relevant=relevant}
  if value>0 then
   if relevant then
    relevantUp=true
    unconditionalUp=unconditionalUp or not conditional(key,class)
   else otherUp=true end
  elseif relevant then relevantDown=true else otherDown=true end
 end
 for _,definition in ipairs(definitions)do entry(definition.key)end
 local extras={}
 for key in pairs(delta)do if not statByKey[key]then extras[#extras+1]=key end end
 table.sort(extras)
 for _,key in ipairs(extras)do entry(key)end
 return out,relevantUp,relevantDown,otherUp,otherDown,unconditionalUp
end

local function compareSlot(candidate,equip,gear,slot,role,details)
 local old=equip[slot]
 local path={slot=slot,label=slots[slot],against=old and old.name,notes={}}
 local notes=path.notes
 local function unknown(reason)
  notes[#notes+1]=reason
  path.status='unknown'
  return path
 end
 if old and not old.where then return unknown('Waiting for the reference item.')end
 if sameItem(candidate,old)then path.status='sidegrade';notes[1]='Same item details.';return path end
 local removed={}
 if old then removed[slot]=old end
 local gripChanges
 if slot==16 or slot==17 then
  local pairedSlot=slot==16 and 17 or 16
  local paired=equip[pairedSlot]
  if gear[pairedSlot]==nil then return unknown('The reference set leaves the '..slots[pairedSlot]:lower()..' unspecified.')end
  if paired and not paired.where then return unknown('Waiting for '..slots[pairedSlot]:lower()..' item details.')end
  if slot==17 and not paired and candidate.where~='INVTYPE_SHIELD'and candidate.where~='INVTYPE_HOLDABLE'then
   return unknown('An off-hand weapon needs a compatible main hand.')
  end
  if paired then
   local main,off=candidate,paired
   if slot==17 then main,off=paired,candidate end
   local fitsPair,reason=R.ComparisonWeaponPair(main,off)
   if reason then return unknown(reason)end
   if slot==16 and fitsPair then
    local restriction=off.restriction or equipRestriction(off.id,off.requiredLevel,'link')
    if restriction or off.restrictionsUncertain then
     return unknown('The reference off hand cannot be verified. '..(restriction or 'Check its equip requirements.'))
    end
   end
   if fitsPair==nil then return unknown('Two-handed weapon compatibility is unverified.')end
   if not fitsPair then
    if slot==17 then return unknown('Needs a compatible main hand. A replacement combination cannot be inferred.')end
    removed[17]=paired
    notes[#notes+1]='Also removes '..(paired.name or 'the off hand')..'.'
   end
  end
  local main,off=slot==16 and candidate or equip[16],slot==17 and candidate or equip[17]
  gripChanges=usesTitanGrip(equip[16],equip[17])~=usesTitanGrip(main,not removed[17]and off)
 end
 if candidate.unknownUnique then return unknown('Unique-equipped limit is unverified.')end
 local pairedSlot=slot>=11 and slot<=14 and (slot%2==0 and slot-1 or slot+1)
 if candidate.unique and pairedSlot and gear[pairedSlot]==nil then
  return unknown('Unique-equipped restrictions need a specified '..slots[pairedSlot]:lower()..' slot.')
 end
 local copies=1
 for other,item in pairs(equip)do
  if other~=slot and not removed[other]then
   if sameCopy(candidate,item.id)then
    path.status='ineligible';notes[#notes+1]='This copy already occupies '..slots[other]:lower()..'.';return path
   end
   if candidate.unique then
    if not item.inspected or item.unknownUnique then
     return unknown('Unique-equipped restrictions cannot be checked against all reference pieces.')
    end
    if candidate.base==item.base or candidate.unique==item.unique then copies=copies+1 end
   elseif sameItem(candidate,item)then
    return unknown('A separate copy for '..slots[other]:lower()..' cannot be verified.')
   end
  end
 end
 if candidate.unique and copies>candidate.uniqueLimit then
  path.status='ineligible';notes[#notes+1]='This placement exceeds the unique-equipped limit.';return path
 end
 local delta,setCounts,enchants={},{},{}
 local complete,tradeoff=true,false
 local function collect(item,itemSlot,sign)
  addStats(delta,item,itemSlot,sign)
  if not item.stats or not item.inspected then complete=false end
  if item.set then setCounts[item.set]=(setCounts[item.set]or 0)+sign end
  if item.enchant~=0 then enchants[item.enchant]=(enchants[item.enchant]or 0)+sign end
 end
 collect(candidate,slot,1)
 for itemSlot=1,18 do
  local item=removed[itemSlot]
  if item then collect(item,itemSlot,-1)end
 end
 local gain,loss=false,false
 for _,count in pairs(enchants)do gain=gain or count>0;loss=loss or count<0 end
 local function socketed(item)
  return item and (item.sockets or item.gems~='0:0:0:0')
 end
 local sameSockets=old and old.base==candidate.base and old.gems==candidate.gems and old.sockets==candidate.sockets
 local sockets=not sameSockets and (socketed(candidate)or socketed(old))
 if slot~=17 then sockets=sockets or socketed(removed[17])end
 local changedWeapon=weapon(candidate)and (not candidate.dps or not candidate.speed or not candidate.damageType)
 local randomAffix=candidate.suffix~=0
 for itemSlot,item in pairs(removed)do
  randomAffix=randomAffix or item.suffix~=0
  if weapon(item)then
   local sameType=candidate.where==item.where and ((candidate.subclassID and candidate.subclassID==item.subclassID)or
    (candidate.subclass and candidate.subclass==item.subclass))
   changedWeapon=changedWeapon or itemSlot~=slot or not sameType or not item.dps or not item.speed or item.speed~=candidate.speed
   if not item.damageType or not candidate.damageType then
    changedWeapon=true
    notes[#notes+1]='Weapon damage type could not be verified.'
   elseif item.damageType~=candidate.damageType then
    changedWeapon=true
    notes[#notes+1]='Weapon damage type differs: '..item.damageType..' → '..candidate.damageType..'.'
   end
   if item.speed and candidate.speed and item.speed~=candidate.speed then
    notes[#notes+1]=('Weapon speed: %.2f → %.2f sec.'):format(item.speed,candidate.speed)
   end
  end
 end
 local function trade(text)tradeoff=true;notes[#notes+1]=text end
 if gain or loss then trade(gain and loss and 'Enchant changes. Review both enchant effects.'or
  gain and 'Adds an enchant. Its effect is unvalued.'or 'Loses an enchant. Its effect is unvalued.')end
 if sockets then trade('Socket, gem, or socket bonus differences need review.')end
 if changedWeapon then trade('Weapon type, speed, or hand combination needs review.')end
 if gripChanges then trade('This changes whether the weapon combination uses Titan Grip.')end
 if candidate.effect then trade('Candidate effect: '..candidate.effect)end
 for itemSlot=1,18 do
  local item=removed[itemSlot]
  if item and item.effect then trade('Reference effect: '..item.effect)end
 end
 local sets={}
 for name,count in pairs(setCounts)do if count~=0 then sets[#sets+1]=name end end
 table.sort(sets)
 for _,name in ipairs(sets)do
  local count,bonuses=0,{}
  local function addBonuses(item)
   for threshold,text in pairs(item.bonuses or {})do bonuses[threshold]=text end
  end
  if candidate.set==name then addBonuses(candidate)end
  for pieceSlot=1,18 do
   local id=gear[pieceSlot]
   if slots[pieceSlot]and id and id~=0 then
    local piece=equip[pieceSlot]or details(id)
    if piece and piece.set==name then count=count+1;addBonuses(piece)end
   end
  end
  local after=count+setCounts[name]
  trade(('%+d %s piece count (%d → %d in the reference).'):format(setCounts[name],name,count,after))
  local thresholds={}
  for threshold in pairs(bonuses)do
   if (count>=threshold)~=(after>=threshold)then thresholds[#thresholds+1]=threshold end
  end
  table.sort(thresholds)
  for _,threshold in ipairs(thresholds)do
   notes[#notes+1]=('%d-piece threshold: %s'):format(threshold,bonuses[threshold])
  end
 end
 if not complete then notes[#notes+1]='Some item stats or tooltip details are unavailable.'end
 if randomAffix then notes[#notes+1]='The client may omit stats from random affixes.'end
 if candidate.restrictionsUncertain then notes[#notes+1]='Some equip requirements could not be verified.' end
 local stats,up,down,otherUp,otherDown,reliableUp=changes(delta,role)
 path.stats=stats
 if not complete or candidate.restrictionsUncertain or randomAffix then path.status='unknown'
 elseif tradeoff or up and (down or otherDown)or down and otherUp then path.status='mixed'
 elseif reliableUp then path.status='clear_upgrade'
 elseif up then path.status='unknown';notes[#notes+1]='The gains depend on your build or combat rating caps.'
 elseif down then path.status='downgrade'
 else path.status='sidegrade' end
 if role=='general'and #stats>0 and not tradeoff then
  path.status='unknown';notes[#notes+1]='Choose a comparison role to interpret the stat changes.'
 end
 return path
end

function R.CompareEquipment(link,gear,role,waiting)
 local now=GetTime()
 local function details(id)
  local item=getDetails(id,now)
  if waiting and item and item.retry then waiting[item.base]=true end
  return item
 end
 local candidate=details(link)
 if not candidate then return end
 if not candidate.where then return {status='unknown',reason='Waiting for item details.'}end
 if candidate.where==''or candidate.where=='INVTYPE_BAG'or candidate.where=='INVTYPE_QUIVER'or
  candidate.where=='INVTYPE_AMMO'or candidate.where=='INVTYPE_BODY'or candidate.where=='INVTYPE_TABARD'or
  candidate.subclassID==20 and candidate.where=='INVTYPE_2HWEAPON'or candidate.subclass=='Fishing Poles' then return end
 local allowed,reason,uncertain=R.ComparisonSlots(candidate)
 if reason then return {status='ineligible',reason=reason}end
 if #allowed==0 and uncertain then return {status='unknown',reason='Dual Wield eligibility could not be verified.'}end
 if #allowed==0 then return end
 local equip={}
 for slot,id in pairs(gear)do
  if slots[slot]and id~=0 then
   local normalized=R.ItemID(id)
   if normalized and (candidate.unique or normalized==candidate.id or
    type(normalized)=='string'and sameCopy(candidate,normalized))then equip[slot]=details(normalized)end
  end
 end
 for _,slot in ipairs(allowed)do
  if gear[slot]~=nil then
   equip[slot]=equip[slot]or details(gear[slot])
   if slot==16 or slot==17 then
    local paired=slot==16 and 17 or 16
    equip[paired]=equip[paired]or details(gear[paired])
   end
  end
 end
 local result={paths={}}
 local status,closed
 for _,slot in ipairs(allowed)do
  if gear[slot]~=nil then
   local path=compareSlot(candidate,equip,gear,slot,role,details)
   result.paths[#result.paths+1]=path
   if path.status~='ineligible'then
    if not status then status=path.status
    elseif status=='unknown'or path.status=='unknown'then status='unknown'
    elseif status~=path.status then status='mixed'end
   else closed=true end
  end
 end
 if #result.paths==0 then
  return {status='unknown',reason='The reference set does not specify a slot for this item.'}
 end
 result.status=status or closed and 'ineligible'or 'unknown'
 if uncertain and result.status=='clear_upgrade'then
  result.status='unknown';result.reason='Dual Wield eligibility could not be verified.'
 end
 return result
end
end
local function offerNativeBagItems(slot,offerBagItem)
 if not (GetInventoryItemsForSlot and EquipmentManager_UnpackLocation)then return false end
 local items={}
 GetInventoryItemsForSlot(slot,items)
 local locations={}
 for location in pairs(items)do
  if type(location)=='number'and location>=0 then locations[#locations+1]=location end
 end
 table.sort(locations)
 for _,location in ipairs(locations)do
  local player,bank,bags,index,bag=EquipmentManager_UnpackLocation(location)
  if flag(player)and not flag(bank)and flag(bags)and bag and bag>=0 and bag<=(NUM_BAG_SLOTS or 4)then
   offerBagItem(bag,index)
  end
 end
 return true
end
function R.Choices(slot,includeCurrent,includeEmpty)
 local out,seen={},{}
 local current=R.GetID(slot)
 local saved=R.Data()
 local dualWield,titanGrip
 if slot==17 then dualWield,titanGrip=wieldingCapabilities()end
 local function offer(id,wornSlot,bag,index)
  if id==0 or seen[id]or not includeCurrent and current==id
   or saved.options.AllowHidden and R.IsHidden(id)then return end
  local name,link,quality,where,icon,requiredLevel=R.ItemInfo(id)
  if not name or not fits(slot,where,dualWield,titanGrip)or equipRestriction(id,requiredLevel,bag and 'bag')then return end
  if saved.options.HideTradables and bag and C_Item and C_Item.IsBound and ItemLocation then
   if not C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag,index))then return end
  end
  seen[id]=true
  out[#out+1]={id=id,name=name,link=link,quality=quality,icon=icon,slot=wornSlot,bag=bag,index=index}
 end
 local function offerBagItem(bag,index)
  local _,_,locked=GetContainerItemInfo(bag,index)
  if not flag(locked)then offer(R.GetID(bag,index),nil,bag,index)end
 end
 if not offerNativeBagItems(slot,offerBagItem)then
  for bag=0,NUM_BAG_SLOTS or 4 do
   for index=1,GetContainerNumSlots(bag)do offerBagItem(bag,index)end
  end
 end
 offer(current,slot)
 if slot==11 or slot==12 or slot==13 or slot==14 then
  local pairedSlot=slot%2==0 and slot-1 or slot+1
  offer(R.GetID(pairedSlot),pairedSlot)
 end
 table.sort(out,function(a,b)return a.name<b.name or a.name==b.name and a.id<b.id end)
 if includeEmpty~=false and saved.options.AllowEmpty and (includeCurrent or current~=0)then
  out[#out+1]={id=0,name=includeCurrent and 'Leave empty when equipping the set' or 'Unequip item'}
 end
 return out
end
local bindOwner
local bindButtons={}
local slotBindings={}
local function bindingKey(key)
 key=safeText(key)
 return key and key:match('^%s*(.-)%s*$'):upper()
end
local activeKeys={}
local function boundElsewhere(key)
 if not GetBindingAction then return false end
 local base=GetBindingAction(key)
 if base and base~=''then return true end
 local override=GetBindingAction(key,true)
 return override and override~=''and override~=activeKeys[key]
end
function R.RefreshBindings()
 if InCombatLockdown()or not SetOverrideBindingClick or not ClearOverrideBindings then return end
 if not bindOwner then bindOwner=CreateFrame('Frame')end
 ClearOverrideBindings(bindOwner)
 activeKeys={}
 if not R.active then return end
 local saved=R.Data()
 local used,index={},0
 local names={}
 for name in pairs(saved.sets)do names[#names+1]=name end
 table.sort(names)
 for _,name in ipairs(names)do
  local key=bindingKey(saved.sets[name].key)
  if key and key~=''and not used[key] then
   index=index+1
   local button=bindButtons[index]
   if not button then
    button=CreateFrame('Button','StormUIGearSetBinding'..index,bindOwner,'SecureActionButtonTemplate')
    button:RegisterForClicks('LeftButtonUp')
    button:SetScript('PreClick',function(self)
     if R.EquipSet(self.set,false,true)and InCombatLockdown()and R.queuedSet and EquipItemByName then
      bindAttempt={request=R.queuedSet,equip=self.combatEquip}
     end
    end)
    button:SetScript('PostClick',function()
     bindAttempt=nil
     if pendingBind then watchBindPopup(pendingBind)end
    end)
    button:Hide();bindButtons[index]=button
   end
   local buttonName=button:GetName()
   -- Bind the item identity, never bag coordinates that change after sorting.
   local lines,equip={},{}
   for _,slot in ipairs({16,17,18,0})do
    local item=saved.sets[name].equip[slot]
    if item and item~=0 and R.BaseID(item)>0 then
     local command=slot==0 and '/equip [combat] 'or '/equipslot [combat] '..slot..' '
     lines[#lines+1]=command..R.ItemLink(R.ItemID(item))
     if slot~=0 then equip[slot]=item end
    end
   end
   button:SetAttribute('type','macro')
   button:SetAttribute('macrotext',table.concat(lines,'\n'))
   button.set,button.combatEquip=name,equip
   SetOverrideBindingClick(bindOwner,false,key,buttonName,'LeftButton');used[key]=true
   activeKeys[key]='CLICK '..buttonName..':LeftButton'
  end
 end
 for slot=1,19 do
  local key=bindingKey(saved.slotKeys[slot])
  if key and key~=''and not used[key]and not boundElsewhere(key)then
   local button=slotBindings[slot]
   if not button then
    button=CreateFrame('Button','StormUIGearSlotBinding'..slot,bindOwner,'SecureActionButtonTemplate')
    button:RegisterForClicks('LeftButtonUp')
    button:SetAttribute('type','item');button:SetAttribute('slot',slot)
    slotBindings[slot]=button
   end
   local name=button:GetName()
   SetOverrideBindingClick(bindOwner,false,key,name,'LeftButton')
   used[key]=true;activeKeys[key]='CLICK '..name..':LeftButton'
  end
 end
end
function R.CheckSetBinding(name,key)
 key=bindingKey(key)
 if not key then return false,'Choose a valid key.'end
 if key~=''then
  local data=R.Data()
  local set=data.sets[name]
  if (not set or bindingKey(set.key)~=key)and boundElsewhere(key)then return false,'That key is already used by another action.'end
  for other,record in pairs(data.sets)do
   if other~=name and bindingKey(record.key)==key then return false,'That key is already used by another set.'end
  end
  for _,other in pairs(data.slotKeys)do
   if bindingKey(other)==key then return false,'That key is already used by an equipment slot.'end
  end
 end
 return true,key
end
function R.BindSet(name,key)
 local set=R.Data().sets[name]
 if not set or InCombatLockdown()then return false end
 local ok,result=R.CheckSetBinding(name,key)
 if not ok then return false,result end
 key=result
 set.key=key~=''and key or nil
 R.RefreshBindings()
 return true
end
function R.BindSlot(slot,key)
 slot=slotNumber(slot);key=bindingKey(key)
 if not slot or slot==0 or not key or not R.active or InCombatLockdown()then return false end
 local data=R.Data()
 if key~=''then
  if boundElsewhere(key)then return false,'That key is already used by another action.'end
  for _,set in pairs(data.sets)do
   if bindingKey(set.key)==key then return false,'That key is already used by an equipment set.'end
  end
  for other,binding in pairs(data.slotKeys)do
   if other~=slot and bindingKey(binding)==key then return false,'That key is already used by another slot.'end
  end
 end
 data.slotKeys[slot]=key~=''and key or nil
 R.RefreshBindings()
 return true
end
local function ready(id)
 if not GetItemCooldown then return true end
 local start,duration,enabled=GetItemCooldown(R.BaseID(id))
 return (not start or start==0 or start+(duration or 0)<=GetTime())and enabled~=0
end
local function applyQueues(saved)
 if not saved.options.EnableQueues then return end
 local function activeBuff(slot)
  if not GetItemSpell or not UnitAura then return false end
  local spell=GetItemSpell(R.BaseID(R.GetID(slot)))
  return spell and UnitAura('player',spell)
 end
 for slot,queue in pairs(saved.queues)do
  local current=R.GetID(slot)
  local cooling=not ready(current)
  local declined=declinedQueueItems[slot]
  if declined and (declined.worn~=current or not cooling)then declinedQueueItems[slot]=nil;declined=nil end
  if queue.enabled and cooling and not activeBuff(slot)
   and (slot~=13 and slot~=14 or not activeBuff(27-slot))then
   local choices=R.Choices(slot,false)
   for _,id in ipairs(queue.items)do
    if (not declined or not declined.items[id])and ready(id)then
     for _,choice in ipairs(choices)do
      if choice.id==id and choice.bag and R.Equip({[slot]=id})then return end
     end
    end
   end
  end
 end
end
local ruleTests={
 mounted=function()return IsMounted and flag(IsMounted())end,
 combat=function()return UnitAffectingCombat and flag(UnitAffectingCombat('player'))end,
 stealth=function()return IsStealthed and flag(IsStealthed())end,
 swimming=function()return IsSwimming and flag(IsSwimming())end,
}
local ruleOrder={'combat','stealth','mounted','swimming'}
local previousRules={}
local instanceTypes={none=true,party=true,raid=true,pvp=true,arena=true}
local function namedAura(value)
 if not UnitAura then return end
 local id=tonumber(value)
 if id then value=GetSpellInfo and GetSpellInfo(id)end
 if value then return not not UnitAura('player',value,nil,'HELPFUL')end
end
local function samePlace(query,value)
 local name=query and query()
 return type(name)=='string'and name:lower()==value:lower()
end
local customTests={
 aura=function(value)return namedAura(value)==true end,
 missingAura=function(value)return namedAura(value)==false end,
 zone=function(value)return samePlace(GetZoneText,value)end,
 subzone=function(value)return samePlace(GetSubZoneText,value)end,
 instance=function(value)
  if not IsInInstance then return false end
  local inside,kind=IsInInstance()
  return (flag(inside)and kind or 'none')==value
 end,
 talent=function(value)return GetActiveTalentGroup and GetActiveTalentGroup()==tonumber(value)end,
 form=function(value)return GetShapeshiftForm and GetShapeshiftForm()==tonumber(value)end,
}
R.CustomRuleKinds={
 {value='aura',label='Has a buff',hint='Enter a buff name or spell ID.'},
 {value='missingAura',label='Missing a buff',hint='Enter a buff name or spell ID.'},
 {value='zone',label='Zone',hint='Enter the zone name exactly as displayed.'},
 {value='subzone',label='Subzone',hint='Enter the subzone name exactly as displayed.'},
 {value='instance',label='Instance type',hint='Enter none, party, raid, pvp, or arena.'},
 {value='talent',label='Talent group',hint='Enter 1 or 2 for the active talent group.'},
 {value='form',label='Shapeshift form',hint='Enter a form index. Use 0 for no form.'},
}
function R.SetCustomRule(index,kind,value,name,enabled)
 if not R.active or InCombatLockdown()or not customTests[kind]then return false end
 local data=R.Data()
 if not data.sets[name]then return false,'Choose an equipment set.'end
 value=safeText(value)
 value=value and value:match('^%s*(.-)%s*$')
 if not value or value==''then return false,'Enter a condition value.'end
 if kind=='instance'then
  value=value:lower()
  if not instanceTypes[value]then return false,'Enter none, party, raid, pvp, or arena.'end
 elseif kind=='talent'and value~='1'and value~='2' then return false,'Enter talent group 1 or 2.'
 elseif kind=='form'and not value:match('^%d+$')then return false,'Enter a form index. Use 0 for no form.'end
 local rules=data.customRules
 if index and not rules[index]then return false end
 index=index or #rules+1
 local old=rules[index];if old then previousRules[old]=nil end
 rules[index]={kind=kind,value=value,set=name,enabled=enabled==true}
 R.Schedule()
 return true,index
end
function R.DeleteCustomRule(index)
 local rules=R.Data().customRules
 if rules[index]then
  previousRules[rules[index]]=nil
  table.remove(rules,index)
 end
end
local function evaluateRule(saved,key,rule,matches,observe)
 if matches and not previousRules[key]then
  if observe or not saved.sets[rule.set]or R.IsSetEquipped(rule.set)or pvpRestricted(saved.sets[rule.set])then
   previousRules[key]=true
  elseif canEquip()and R.EquipSet(rule.set,true)then previousRules[key]=true;return true end
 elseif not matches then previousRules[key]=nil end
end
local function runRules(saved,observe)
 if not saved.options.EnableEvents then
  if next(previousRules)then previousRules={}end
  return
 end
 for _,name in ipairs(ruleOrder)do
  local rule=saved.rules[name]
  if evaluateRule(saved,name,rule,rule and rule.enabled and ruleTests[name](),observe)then return true end
 end
 for _,rule in ipairs(saved.customRules)do
  local condition=customTests[rule.kind]
  if evaluateRule(saved,rule,rule,rule.enabled and condition and condition(rule.value),observe)then return true end
 end
end
nextWork=function()
 bindAttempt=nil
 if settleBind()then return end
 if R.transaction then step();return end
 driver:SetScript('OnUpdate',nil)
 if not scheduled or not R.active then return end
 scheduled=false
 local request=R.queuedSet
 if request then
  if request.before and request.checkGear and validRequest(request)then
   request.checkGear=nil
   for slot in pairs(combatSlots)do
    local old=request.before[slot]
    if (request.equip[slot]~=nil or slot==17 and request.equip[16])and R.GetID(slot)~=old then request.old[slot]=old end
   end
   if matchesEquip(request.equip)then
    completeEquip(request.resultName,request.old,request)
    setQueued(nil);R.Paint();return
   end
  end
  if not validRequest(request)then R.CancelQueuedSet()
  elseif InCombatLockdown()then
   if request.tryCombat then startCombatSet(request)end
   return
  elseif request.ready then
   local blocked,retry=equipBlocked()
   if retry then
    if retry=='cursor'then driver:RegisterEvent('CURSOR_UPDATE')
    else driver:UnregisterEvent('CURSOR_UPDATE')end
    if request.blocked~=retry then
     request.blocked=retry
     notify(blocked..' '..request.name..' is still queued.')
    end
    return
   end
   -- Keep the badge until the last protected slot has been confirmed.
   R.queuedSet=nil
   if E.GearRack then E.GearRack.queuedSet=nil end
   driver:UnregisterEvent('CURSOR_UPDATE')
   local ok,message=startEquip(request.equip,request.resultName,false,request)
   if ok then runRules(R.Data(),true)
   else notify(message);R.Paint()end
   return
  else return end
 end
 local saved=R.Data()
 if not runRules(saved)and canEquip()then applyQueues(saved)end
end
local function schedule()
 if not R.active then return end
 scheduled=true
 driver:SetScript('OnUpdate',nextWork)
end
R.Schedule=schedule
local events={'BAG_UPDATE','BAG_UPDATE_COOLDOWN','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','PLAYER_ALIVE','PLAYER_UNGHOST',
 'PLAYER_EQUIPMENT_CHANGED','PLAYER_ENTERING_WORLD','PLAYER_MOUNT_DISPLAY_CHANGED','UPDATE_SHAPESHIFT_FORM',
 'UNIT_AURA','PLAYER_CONTROL_GAINED','ZONE_CHANGED','ZONE_CHANGED_INDOORS','ZONE_CHANGED_NEW_AREA',
 'ACTIVE_TALENT_GROUP_CHANGED','UPDATE_BINDINGS','EQUIP_BIND_CONFIRM','AUTOEQUIP_BIND_CONFIRM'}
function R.SetActive(value)
 if R.active==value then return true end
 if InCombatLockdown()then return false end
 R.active=value
 if value then
  R.Data()
  for _,event in ipairs(events)do driver:RegisterEvent(event)end
  schedule()
 else
  local bind=pendingBind
  if bind then
   if waitingForBindAnswer(bind)then bind.popup:Hide()end
   returnBindCursor(bind,bind.accepted and bindEquipped(bind,R.GetID(bind.slot)))
  end
  pendingBind=nil
  R.CancelQueuedSet()
  R.editorSetRequest=nil
  declinedQueueItems={}
  R.transaction=nil;scheduled=false;previousRules={}
  driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil)
  if R.CloseFlyout then R.CloseFlyout()end
 end
 R.RefreshBindings()
 if R.RefreshSlotButtons then R.RefreshSlotButtons()end
 return true
end
driver:SetScript('OnEvent',function(_,event,unit)
 if not R.active or event=='UNIT_AURA'and unit~='player'then return end
 if bindPopups[event]then onBindConfirm(bindPopups[event],unit);return end
 if R.queuedSet and (event=='PLAYER_EQUIPMENT_CHANGED'or event=='BAG_UPDATE'or event=='PLAYER_REGEN_ENABLED')then
  R.queuedSet.checkGear=true
 end
 if event=='PLAYER_EQUIPMENT_CHANGED'and not R.transaction then R.Paint()end
 if event=='PLAYER_REGEN_ENABLED'or event=='UPDATE_BINDINGS'then R.RefreshBindings()end
 if event=='PLAYER_REGEN_ENABLED'and R.queuedSet then R.queuedSet.ready=true end
 if (event=='BAG_UPDATE_COOLDOWN'or event=='PLAYER_ENTERING_WORLD')and R.PaintSlotButtons then R.PaintSlotButtons()end
 schedule()
end)
