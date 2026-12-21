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
local function equipBlocked()
 if not R.active or not swapProfile()then return 'Gear Rack is disabled.'end
 if UnitIsDeadOrGhost and flag(UnitIsDeadOrGhost('player'))then return 'You cannot swap equipment while dead.','dead'end
 if cursorOccupied()or SpellIsTargeting and flag(SpellIsTargeting())then return 'Clear the cursor before swapping equipment.','cursor'end
 if not PickupInventoryItem or not PickupContainerItem then return 'Equipment swapping is unavailable.'end
end
local function canEquip()
 return not InCombatLockdown()and not equipBlocked()
end
local function moveItem(change)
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
  EquipItemByName(link,target)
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
  PickupInventoryItem(target)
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
 if not moveItem(change)then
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
local function wieldingCapabilities()
 local dualWield
 if CanDualWield then dualWield=flag(CanDualWield())
 else
  local class=UnitClass and select(2,UnitClass('player'))
  dualWield=not cannotDualWield[class]
 end
 local titanGrip
 if CanTitanGrip then titanGrip=flag(CanTitanGrip())
 elseif IsSpellKnown then titanGrip=flag(IsSpellKnown(46917))end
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
 local level=UnitLevel and UnitLevel('player')
 local dualWield,titanGrip
 if slot==17 then dualWield,titanGrip=wieldingCapabilities()end
 local function offer(id,wornSlot,bag,index)
  if id==0 or seen[id]or not includeCurrent and current==id
   or saved.options.AllowHidden and R.IsHidden(id)then return end
  local name,link,quality,where,icon,requiredLevel=R.ItemInfo(id)
  if not name or not fits(slot,where,dualWield,titanGrip)or (level and requiredLevel and level<requiredLevel)then return end
  if bag and C_PlayerInfo and C_PlayerInfo.CanUseItem and not flag(C_PlayerInfo.CanUseItem(R.BaseID(id)))then return end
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
    button:SetScript('PreClick',function(self)R.EquipSet(self.set,false,true)end)
    button:Hide();bindButtons[index]=button
   end
   local buttonName=button:GetName()
   -- Bind the item identity, never bag coordinates that change after sorting.
   local lines={}
   for _,slot in ipairs({16,17,18,0})do
    local item=saved.sets[name].equip[slot]
    if item and item~=0 and R.BaseID(item)>0 then
     local command=slot==0 and '/equip [combat] 'or '/equipslot [combat] '..slot..' '
     lines[#lines+1]=command..R.ItemLink(R.ItemID(item))
    end
   end
   button:SetAttribute('type','macro')
   button:SetAttribute('macrotext',table.concat(lines,'\n'))
   button.set=name;SetOverrideBindingClick(bindOwner,false,key,buttonName,'LeftButton');used[key]=true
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
  if queue.enabled and not ready(current)and not activeBuff(slot)
   and (slot~=13 and slot~=14 or not activeBuff(27-slot))then
   local choices=R.Choices(slot,false)
   for _,id in ipairs(queue.items)do
    if ready(id)then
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
 'ACTIVE_TALENT_GROUP_CHANGED','UPDATE_BINDINGS'}
function R.SetActive(value)
 if R.active==value then return true end
 if InCombatLockdown()then return false end
 R.active=value
 if value then
  R.Data()
  for _,event in ipairs(events)do driver:RegisterEvent(event)end
  schedule()
 else
  R.CancelQueuedSet()
  R.editorSetRequest=nil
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
 if R.queuedSet and (event=='PLAYER_EQUIPMENT_CHANGED'or event=='BAG_UPDATE'or event=='PLAYER_REGEN_ENABLED')then
  R.queuedSet.checkGear=true
 end
 if event=='PLAYER_EQUIPMENT_CHANGED'and not R.transaction then R.Paint()end
 if event=='PLAYER_REGEN_ENABLED'or event=='UPDATE_BINDINGS'then R.RefreshBindings()end
 if event=='PLAYER_REGEN_ENABLED'and R.queuedSet then R.queuedSet.ready=true end
 if (event=='BAG_UPDATE_COOLDOWN'or event=='PLAYER_ENTERING_WORLD')and R.PaintSlotButtons then R.PaintSlotButtons()end
 schedule()
end)
