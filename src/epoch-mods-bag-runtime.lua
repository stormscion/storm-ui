-- Storm UI merchant, bag search, and fast-loot runtime.
do
local E=EpochModsStormscion
local B=E and E.Bags;local Q=B and B.QoL
if not Q then return end
local C,M=E.CPA,E.FeatureSettings
local function FormatMerchantCoins(amount)
 local text=GetCoinText and GetCoinText(amount)
 if text and text:find('%S')then return text end
 text=GetCoinTextureString and GetCoinTextureString(amount,12)
 if text and text:find('%S')then return text end
 return tostring(amount)..'c'
end
local yes=E.CPA.IsClientFlag
local function merchantActionsSafe()
 return not InCombatLockdown()and not GetCursorInfo()and not B.IsOrganizing()
  and not (UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))
end
local function merchantShown()
 return MerchantFrame and MerchantFrame:IsShown()
end
local function canUseMerchant()
 return merchantShown()and MerchantFrame.selectedTab~=2
  and not (InRepairMode and yes(InRepairMode()))and merchantActionsSafe()
end
-- Only run the scheduler while a merchant action or search refresh is pending.
local driver=CreateFrame('Frame');Q.driver=driver
local sale,updateSale,searchAt,searchStorage,searchListening
local repairAt,repairTick
local saleAt,saleUntil,saleTick
local closeAt,closeVisit
local visitStarted,merchantGUID,merchantHooks
local merchantWasBusy
local function saleEnabled()
 return Q.Active('vendorSell')or (B.DestroyItems and B.DestroyItems.HasVendorMarks
  and E.ModuleEnabled('bags')and M.CanOwn()and B.DestroyItems.HasVendorMarks())
end
function Q.IsSelling()return sale~=nil end
function Q.IsMerchantBusy()return repairAt~=nil or saleAt~=nil or Q.IsSelling()end
-- Restock keeps its queue while a merchant close is being checked.
function Q.IsMerchantOpen()return visitStarted and not closeAt and merchantShown()end
function Q.CanRestock()return Q.IsMerchantOpen()and canUseMerchant()and not Q.IsMerchantBusy()end
local function notifyMerchantIdle()
 if not merchantWasBusy or Q.IsMerchantBusy()then return end
 merchantWasBusy=nil
 if E.Automation and E.Automation.MerchantReady then E.Automation.MerchantReady()end
 if B.AutoSort then B.AutoSort.VendorActionsFinished()end
end
local function tick()
 local now=GetTime()
 if closeAt then
  if now<closeAt then return end
  if merchantShown()then closeAt=nil else closeVisit()end
 end
 if repairAt and now>=repairAt then repairTick(now)end
 if saleAt and not repairAt and now>=saleAt then saleTick(now)end
 if sale then
  local enabled=sale.general and Q.Active('vendorSell')or not sale.general and saleEnabled()
  if not enabled or not canUseMerchant()then Q.StopSelling()
  elseif not repairAt and now>=sale.next then updateSale(now)end
 end
 if searchAt and now>=searchAt then searchAt=nil;searchStorage()end
 if not Q.IsMerchantBusy()then
  notifyMerchantIdle()
  if not searchAt and not closeAt then driver:SetScript('OnUpdate',nil)end
 end
end
local function wake()
 if Q.IsMerchantBusy()then merchantWasBusy=true end
 driver:SetScript('OnUpdate',tick)
 driver:Show()
end
local function queueSearchRefresh()
 if searchListening and not searchAt then searchAt=GetTime()+.1;wake()end
end
Q.RefreshStorageSearch=queueSearchRefresh
local seller=CreateFrame('Frame');Q.seller=seller
function Q.StopSelling()
 sale,saleAt,saleUntil=nil,nil,nil
 seller:UnregisterAllEvents()
end
local function finishSale()
 local total=sale.total
 local summary=sale.config.chatSummary
 Q.StopSelling()
 if total>0 then
  if summary then E.Print('Sold junk for '..FormatMerchantCoins(total)..'.')end
  if B.AutoSort then B.AutoSort.VendorSaleFinished()end
 end
end
local function isSellable(visit,bag,slot,link,count,locked,slotQuality,priority)
 local id=tonumber(link:match('item:(%d+)'))
 if not id then return end
 local marks=visit.marks
 local vendorMarked=marks and B.IsSaleMark(marks[id])
 if priority then
  if vendorMarked then
   if visit.general then return B.MarkedVendorPrice(bag,slot,link,count)end
  elseif visit.rules and visit.rules.marks[id]==true and B.IsMarkedDestroyJunk(id)then
   if locked then return nil,'pending'end
   return B.DestroyItems.VendorPrice(visit.rules,bag,slot,link,count)
  end
  return
 end
 if vendorMarked or id==6948 or B.IsVendorQuestSlot(bag,slot,id)then return end
 local _,_,quality,_,_,class,_,_,_,_,price,classID=GetItemInfo(link)
 if B.IsVendorQuestClass(class,classID,visit.questClass)then return end
 quality=quality or slotQuality
 local automatic=quality==0 and not visit.exceptions[id]
  or quality==1 and (visit.exceptions[id]or (visit.supplies and Q.CanSellSupply(visit.supplies,bag,slot,count,locked)))
 if not automatic then
  if quality==nil and visit.exceptions[id]then return nil,'pending'end
  return
 end
 if B.IsMarkedDestroyJunk and B.IsMarkedDestroyJunk(id)then return end
 if not class or type(price)~='number'then return nil,'pending'end
 if price>0 then return price end
end
local saleInterval,confirmationTime=.1,1.5
updateSale=function(now)
 local visit=sale
 visit.next=now+saleInterval
 local pending=visit.pending
 for index=#pending,1,-1 do
  local request=pending[index]
  local link=GetContainerItemLink(request.bag,request.slot)
  local remaining=0
  if link==request.link then
   local _,count=GetContainerItemInfo(request.bag,request.slot)
   remaining=count or 0
  end
  if remaining<request.count then
   local removed=request.count-remaining
   visit.total=visit.total+removed*request.price
   table.remove(pending,index)
  elseif now>=request.deadline then table.remove(pending,index)end
 end
 if #pending>0 then return end
 local sent,waiting=0,false
 -- Share one batch budget across both passes. Ordinary visits skip the first.
 local function scan(priority)
  for bag=0,NUM_BAG_SLOTS or 4 do
   for slot=1,GetContainerNumSlots(bag)do
    local key=bag*1000+slot
    if not visit.attempted[key]then
     local texture,count,locked,quality=GetContainerItemInfo(bag,slot)
     if type(count)=='number'and count>=1 then
      local link=GetContainerItemLink(bag,slot)
      local price,reason
      locked=yes(locked)
      if link then price,reason=isSellable(visit,bag,slot,link,count,locked,quality,priority)
      elseif priority or quality==0 then reason='pending'end
      if price and locked or reason=='pending'then waiting=true
      elseif price then
       visit.attempted[key]=true
       pending[#pending+1]={bag=bag,slot=slot,link=link,count=count,price=price,deadline=now+confirmationTime}
       UseContainerItem(bag,slot)
       if sale~=visit or closeAt or not canUseMerchant()then return end
       sent=sent+1
       if sent>=12 then return end
      end
     elseif texture and priority then
      waiting=true
     end
    end
   end
  end
  return true
 end
 if visit.priority then
  if not scan(true)then return end
  if waiting and now<visit.untilTime then return end
  visit.priority=nil;waiting=false
  if sent>0 then return end
 end
 if visit.general then
  if visit.supplies==nil then
   visit.supplies=Q.PlanSmartSales and Q.PlanSmartSales(visit.config,visit.exceptions)or false
  end
  if not scan(false)then return end
 end
 if sent==0 and (not waiting or now>=visit.untilTime)then finishSale()end
end
local function startSelling(now)
 local config=M.Group('bags','vendorSell')
 local exceptions={}
 for id in tostring(config.exclude or ''):gmatch('%d+')do exceptions[tonumber(id)]=true end
 sale={config=config,exceptions=exceptions,attempted={},pending={},total=0,next=now,untilTime=now+5}
 sale.general=Q.Active('vendorSell')
 sale.rules=B.DestroyItems and B.DestroyItems.VendorRules and B.DestroyItems.VendorRules(config)
 sale.marks=B.JunkMarks and B.JunkMarks()
 sale.priority=sale.rules or sale.general and sale.marks and next(sale.marks)
 if sale.general then sale.questClass=select(6,GetItemInfo(2794))end
 seller:RegisterEvent('ITEM_LOCK_CHANGED')
 seller:RegisterEvent('BAG_UPDATE')
 seller:RegisterEvent('GET_ITEM_INFO_RECEIVED')
 wake()
end
local RepairFrame=CreateFrame('Frame');Q.repairFrame=RepairFrame
local repairSettings,merchantOpen,autoUntil,quoteUntil,repairQuote,pendingRepair,issuingRepair,repairHooks
local nextRepairAttempt,damageAtOpen,lastRepairStatus
local repairWindow,confirmWindow=1.5,1.25
local stockedVendorWait=.2
local merchantWait=5
local maxRepairAttempts=4
local function beginSale(now)
 saleAt=now
 seller:RegisterEvent('UI_ERROR_MESSAGE');wake()
end
local function gearDamage()
 local damage=0
 if GetInventoryItemDurability then
  for slot=1,19 do
   local current,maximum=GetInventoryItemDurability(slot)
   if current and maximum and current<maximum then damage=damage+maximum-current end
  end
 end
 if GetContainerItemDurability then
  for bag=0,NUM_BAG_SLOTS or 4 do
   for slot=1,GetContainerNumSlots(bag)do
    local current,maximum=GetContainerItemDurability(bag,slot)
    if current and maximum and current<maximum then damage=damage+maximum-current end
   end
  end
 end
 return damage,GetInventoryItemDurability and GetContainerItemDurability~=nil
end
local function getRepairQuote()
 if not merchantOpen then return end
 local button=MerchantRepairAllButton
 local buttonShown=button and button:IsVisible()
 local buttonReady=buttonShown and yes(button:IsEnabled())
 if not buttonShown and not yes(CanMerchantRepair())then return end
 local cost,available=GetRepairAllCost()
 if type(cost)=='number'and cost>=0 then return cost,yes(available)or buttonReady,true end
 return nil,false,true
end
function Q.RepairStatus()
 return lastRepairStatus or 'Open a repair merchant to check.'
end
local function scheduleRepair(now)
 repairAt=now+.05;wake()
end
local function interruptSort()
 if not InCombatLockdown()and B.IsOrganizing()and B.InterruptAutomaticSort then B.InterruptAutomaticSort()end
end
local function beginRepair(cost,guild,attempt,now)
 pendingRepair={cost=cost,guild=guild,attempt=attempt,expires=now+confirmWindow}
 scheduleRepair(now)
end
local function requestRepair(cost,now,attempt,damage)
 if GetMoney()<cost then
  lastRepairStatus='Not enough personal funds.'
  return
 end
 lastRepairStatus='Waiting for personal repair.'
 beginRepair(cost,false,attempt,now)
 pendingRepair.damage=damage
 issuingRepair=true
 RepairAllItems()
 issuingRepair=nil
 return true
end
repairTick=function(now)
 repairAt=nil
 if not merchantOpen then return end
 local cost,available,capable=getRepairQuote()
 if cost then repairQuote=cost end
 local repair=pendingRepair
 if repair then
  local confirmed,complete
  if repair.damage then
   local remaining=gearDamage()
   confirmed=remaining<repair.damage
   complete=confirmed and remaining==0 and (not cost or cost==0)
  else
   confirmed=cost and cost<repair.cost and (cost>0 or gearDamage()==0)
   complete=confirmed and (not repair.attempt or cost==0)
  end
  if not complete and now<repair.expires then scheduleRepair(now);return end
  pendingRepair=nil
  local attempt=repair.attempt
  local retry=attempt and not repair.cancelRetry and repairSettings.enabled
   and (confirmed and not complete and attempt<maxRepairAttempts
    or not confirmed and attempt==1 and (not repair.damage or cost and cost>0))
  if confirmed then
   local message
   if repair.damage then
    message=complete and 'Equipment repaired.'or 'Equipment partially repaired.'
   else
    local funding=repair.guild and ' (guild funds)' or ''
    local remaining=attempt and cost>0 and (' '..FormatMerchantCoins(cost)..' in repairs remain.')or ''
    message='Repaired for '..FormatMerchantCoins(repair.cost-cost)..funding..'.'..remaining
   end
   lastRepairStatus=message
   if repairSettings.summary then E.Print(message)end
  end
  if retry then
   nextRepairAttempt=attempt+1
   autoUntil,quoteUntil=now+merchantWait,nil
  elseif not confirmed and attempt then
   lastRepairStatus='The merchant did not confirm the repair.'
   if repairSettings.summary then E.Print(lastRepairStatus)end
  end
 end
 if autoUntil then
  if not repairSettings.enabled then autoUntil=nil;return end
  if canUseMerchant()then
   if cost and cost>0 and available then
    local attempt=nextRepairAttempt or 1
    autoUntil,nextRepairAttempt=nil,nil
    requestRepair(cost,now,attempt)
    return
   end
   -- Epoch can enable Repair All and return a zero cost while gear is worn.
   -- In that case the native action still works. Verify it by durability.
   if capable and (damageAtOpen==nil or cost==0 and available)then
    local damage,known=gearDamage()
    if damage>0 then damageAtOpen=true
    else damageAtOpen=not known and 'unknown' or false end
    if cost==0 and available and damage>0 then
     local attempt=nextRepairAttempt or 1
     autoUntil,nextRepairAttempt=nil,nil
     requestRepair(cost,now,attempt,damage)
     return
    end
   end
   if cost==0 and damageAtOpen==false then
    autoUntil,nextRepairAttempt=nil,nil;lastRepairStatus='No repair needed.';return
   end
   if capable or nextRepairAttempt then quoteUntil=nil
   else
    -- Wait for delayed capability on a loading merchant. A stocked merchant
    -- with hidden repair controls only needs a short settle period.
    quoteUntil=quoteUntil or now+repairWindow
    if GetMerchantNumItems and GetMerchantNumItems()>0 and GetMerchantItemLink and GetMerchantItemLink(1)then
     quoteUntil=math.min(quoteUntil,now+stockedVendorWait)
    end
   end
  end
  if now<math.min(autoUntil,quoteUntil or autoUntil)then scheduleRepair(now)
  else
   local retry=nextRepairAttempt
   autoUntil,nextRepairAttempt=nil,nil
   if not canUseMerchant()then lastRepairStatus='The merchant was busy.'
   elseif (retry or capable and damageAtOpen==true)and (not cost or cost==0)then lastRepairStatus='A usable repair quote never arrived.'
   elseif cost==0 then lastRepairStatus='No repair needed.'
   elseif capable then lastRepairStatus='The merchant did not offer an available repair.'
   else lastRepairStatus='This merchant did not offer repairs.'end
  end
 end
end
local function manualRepair(guild)
 if issuingRepair or not merchantOpen or not repairSettings then return end
 autoUntil,nextRepairAttempt=nil,nil
 if pendingRepair then pendingRepair.cancelRetry=true;return end
 if not repairSettings.summary then return end
 local now=GetTime()
 local cost=math.max(repairQuote or 0,getRepairQuote()or 0)
 if cost<=0 then return end
 beginRepair(cost,guild,nil,now)
 repairTick(now)
end
local function watchSingleRepair()
 if InRepairMode and InRepairMode()then manualRepair(false)end
end
local function clearRepair()
 merchantOpen,autoUntil,quoteUntil,repairQuote,pendingRepair,repairAt=nil,nil,nil,nil,nil,nil
 nextRepairAttempt,damageAtOpen=nil,nil
 RepairFrame:UnregisterEvent('MERCHANT_UPDATE')
 RepairFrame:UnregisterEvent('UPDATE_INVENTORY_DURABILITY')
end
local function openRepair()
 merchantOpen=true;repairQuote=getRepairQuote()
 RepairFrame:RegisterEvent('MERCHANT_UPDATE')
 RepairFrame:RegisterEvent('UPDATE_INVENTORY_DURABILITY')
end
closeVisit=function()
 if autoUntil or pendingRepair and pendingRepair.attempt then lastRepairStatus='Merchant closed during auto-repair.'end
 visitStarted,merchantGUID,closeAt=nil,nil,nil
 clearRepair();Q.StopSelling()
 local automation=E.Automation
 if automation then automation.MerchantClosed()end
end
local function checkVisitClosed()
 if not closeAt and (visitStarted or merchantOpen or Q.IsMerchantBusy())then
  -- A close event can arrive before FrameXML hides the panel or while it
  -- is changing frames. Only a panel that stays closed ends the visit.
  closeAt=GetTime()+.15
  wake()
 end
end
local function showVisit()
 local guid=UnitGUID and UnitGUID('npc')
 if guid and merchantGUID and guid~=merchantGUID then closeVisit()end
 merchantGUID=guid or merchantGUID
 if merchantShown()then closeAt=nil end
 if not visitStarted then
  local selling=saleEnabled()
  local automation=E.Automation
  if not (repairSettings or selling or automation and automation.RestockEnabled())then return end
  visitStarted=true
  if repairSettings then openRepair()end
  if yes(IsShiftKeyDown())then
   if repairSettings and repairSettings.enabled then lastRepairStatus='Auto-repair skipped with Shift.'end
   return
  end
  local now=GetTime()
  if repairSettings and repairSettings.enabled then
   lastRepairStatus='Waiting for the merchant’s repair quote.'
   autoUntil=now+merchantWait;scheduleRepair(now)
  end
  if selling then beginSale(now)end
  if automation then automation.MerchantOpened(now)end
  if Q.IsMerchantBusy()or automation and automation.IsRestocking()then interruptSort()end
 end
 -- OnShow runs after the native panel has loaded the repair button and quote.
 if autoUntil and not issuingRepair and merchantShown()then repairTick(GetTime())end
end
RepairFrame:SetScript('OnEvent',function(_,event)
 if event=='MERCHANT_CLOSED'then checkVisitClosed()
 elseif event=='MERCHANT_SHOW'then showVisit()
 elseif issuingRepair or closeAt then
  return -- Confirm on the scheduler after the native request returns.
 elseif pendingRepair or autoUntil then
  repairTick(GetTime())
 else
  repairQuote=getRepairQuote()or repairQuote
 end
end)
local function applyMerchant()
 local cfg=M.Group('bags','vendorRepair')
 repairSettings=E.ModuleEnabled('bags')and M.CanOwn()and (cfg.enabled or cfg.summary)and cfg or nil
 if not repairSettings then clearRepair()end
 RepairFrame:RegisterEvent('MERCHANT_SHOW')
 RepairFrame:RegisterEvent('MERCHANT_CLOSED')
 if not merchantHooks and MerchantFrame and MerchantFrame.HookScript then
  merchantHooks=true
  MerchantFrame:HookScript('OnShow',showVisit)
  MerchantFrame:HookScript('OnHide',checkVisitClosed)
 end
 if not repairSettings then return end
 if not merchantOpen and merchantShown()then openRepair()end
 if repairHooks or not hooksecurefunc then return end
 repairHooks=true
 hooksecurefunc('RepairAllItems',function(guild)manualRepair(guild==true or guild==1)end)
 if PickupContainerItem then hooksecurefunc('PickupContainerItem',watchSingleRepair)end
 if PickupInventoryItem then hooksecurefunc('PickupInventoryItem',watchSingleRepair)end
end
saleTick=function(now)
 saleUntil=saleUntil or now+merchantWait
 local selling=saleEnabled()
 if not selling or now>=saleUntil then
  Q.StopSelling();return
 end
 if not canUseMerchant()then saleAt=now+.05;return end
 saleAt,saleUntil=nil,nil
 startSelling(now)
end
seller:SetScript('OnEvent',function(_,event,code,message)
 if event=='ITEM_LOCK_CHANGED'or event=='BAG_UPDATE'or event=='GET_ITEM_INFO_RECEIVED'then
  if sale then sale.next=GetTime()end
 elseif code==46 or ERR_VENDOR_DOESNT_BUY and (code==ERR_VENDOR_DOESNT_BUY or message==ERR_VENDOR_DOESNT_BUY)then Q.StopSelling()end
end)
local inventorySounds={
 [[Sound\Interface\Pickup\putDownRocks_Ore01.wav]],
 [[Sound\Character\Gnome\GnomeMaleErrorMessages\GnomeMale_Err_InventoryFull01.wav]],
 [[Sound\Character\Dwarf\DwarfMaleErrorMessages\DwarfMale_Err_InventoryFull02.wav]],
}
function Q.PreviewInventorySound(index)
 local path=inventorySounds[index];if path then PlaySoundFile(path,'Sound')end
end
local lootDriver=CreateFrame('Frame');Q.autoLoot=lootDriver
local lootEvents={'LOOT_OPENED','LOOT_CLOSED','LOOT_BIND_CONFIRM','OPEN_MASTER_LOOT_LIST','UI_ERROR_MESSAGE','CVAR_UPDATE'}
local openLoot,showingLoot,playedInventorySound
local lootX,lootY,revealAt,cursorLoot,lootHideHooked
local function restoreLootPlacement(frame)
 local saved=cursorLoot
 if not saved then return end
 cursorLoot=nil
 frame:ClearAllPoints()
 for _,point in ipairs(saved.points)do frame:SetPoint(unpack(point,1,5))end
 frame:SetAttribute('UIPanelLayout-enabled',saved.enabled)
 frame:SetAttribute('UIPanelLayout-defined',saved.defined)
 if saved.special then
  for i,name in ipairs(saved.special)do
   if name=='LootFrame'then table.remove(saved.special,i);break end
  end
 end
end
local function useCursorPlacement(frame)
 if frame:IsShown()or InCombatLockdown()and frame:IsProtected()then return end
 if not lootHideHooked then
  frame:HookScript('OnHide',restoreLootPlacement)
  lootHideHooked=true
 end
 local saved={defined=frame:GetAttribute('UIPanelLayout-defined'),enabled=frame:GetAttribute('UIPanelLayout-enabled'),points={}}
 for i=1,frame:GetNumPoints()do saved.points[i]={frame:GetPoint(i)}end
 if UISpecialFrames then
  local exists
  for _,name in ipairs(UISpecialFrames)do if name=='LootFrame'then exists=true;break end end
  if not exists then UISpecialFrames[#UISpecialFrames+1]='LootFrame';saved.special=UISpecialFrames end
 end
 cursorLoot=saved
 -- Keep the native loot lifecycle without letting the side-panel manager move it.
 frame:SetAttribute('UIPanelLayout-defined',true)
 frame:SetAttribute('UIPanelLayout-enabled',false)
 return true
end
local function stopLootReveal()
 revealAt=nil;lootDriver:SetScript('OnUpdate',nil)
end
local function placeLootFrame(frame)
 local scale=frame:GetEffectiveScale()
 local x,y=lootX/scale-40,lootY/scale+95
 local width,height=UIParent:GetWidth()*UIParent:GetEffectiveScale()/scale,UIParent:GetHeight()*UIParent:GetEffectiveScale()/scale
 x=math.max(0,math.min(x,width-frame:GetWidth()))
 y=math.min(height,math.max(y,frame:GetHeight()))
 frame:ClearAllPoints()
 frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',x,y)
 frame:GetCenter() -- Resolve the clamped position before the loot rows are laid out.
end
local function checkLootRows()
 lootDriver:SetScript('OnUpdate',nil)
 local frame=LootFrame
 if not openLoot or not cursorLoot or not frame:IsShown()then return end
 local left,top=frame:GetLeft(),frame:GetTop()
 if not left or not top then return end
 -- Wrath's LootButtonTemplate chains each row to the preceding slot, even
 -- when a successful partial loot has already hidden that slot.
 local previous
 for i=1,LOOTFRAME_NUMBUTTONS or 4 do
  local button=_G['LootButton'..i]
  if not button or button:GetParent()~=frame then break end
  local x,y=button:GetLeft(),button:GetTop()
  if not x or not y or math.abs(x-left-24)>1 or math.abs(y-top+80)>1 then
   button:ClearAllPoints()
   if previous then button:SetPoint('TOP',previous,'BOTTOM',0,-4)
   else button:SetPoint('TOPLEFT',frame,'TOPLEFT',24,-80)end
   button:GetCenter()
  end
  top=top-button:GetHeight()-4
  previous=button
 end
end
local function showNativeLoot(atCursor)
 if not openLoot or showingLoot then return end
 stopLootReveal()
 showingLoot=true
 local frame=LootFrame
 local floating=lootX and (atCursor or GetCVar('lootUnderMouse')=='1')and useCursorPlacement(frame)
 if floating then placeLootFrame(frame)end
 frame.page=1
 if LootFrame_Show then LootFrame_Show(frame)
 elseif ShowUIPanel then ShowUIPanel(frame)
 else frame:Show()end
 if not frame:IsShown()then
  showingLoot=nil
  if floating then restoreLootPlacement(frame)end
 elseif floating and cursorLoot and openLoot then
  -- LootFrame_Show may have moved to the current cursor during delayed loot.
  if GetCVar('lootUnderMouse')=='1'then placeLootFrame(frame)end
  frame:Raise()
  lootDriver:SetScript('OnUpdate',checkLootRows)
 end
end
local function checkRemainingLoot()
 if not revealAt or GetTime()<revealAt then return end
 stopLootReveal()
 if not openLoot or showingLoot then return end
 for slot=1,GetNumLootItems()do
  if select(2,GetLootSlotInfo(slot))then showNativeLoot(true);return end
 end
end
local function lootBlocked(code,message,key)
 return key and (code==key or message==key)
end
lootDriver:SetScript('OnEvent',function(_,event,code,message)
 if event=='LOOT_CLOSED'then
  stopLootReveal()
  openLoot,showingLoot,playedInventorySound=nil,nil,nil
  lootX,lootY=nil,nil
 elseif event=='LOOT_OPENED'then
  if openLoot then return end
  openLoot=true
  lootX,lootY=GetCursorPosition()
  if IsModifiedClick('AUTOLOOTTOGGLE')or code==0 or code==false then showNativeLoot();return end
  local method=GetLootMethod and GetLootMethod()
  local threshold=method=='master'and GetLootThreshold and GetLootThreshold()
  for slot=GetNumLootItems(),1,-1 do
   local _,name,_,quality,locked=GetLootSlotInfo(slot)
   if name then
    if yes(locked) or threshold and quality and quality>=threshold then showNativeLoot();return end
    LootSlot(slot)
    if not openLoot or showingLoot then return end
   end
  end
  -- A server can leave a slot untouched without emitting an inventory error.
  revealAt=GetTime()+.6
  lootDriver:SetScript('OnUpdate',checkRemainingLoot)
 elseif event=='CVAR_UPDATE'then
  if (code=='AUTO_LOOT_DEFAULT'or code=='autoLootDefault')and GetCVar('autoLootDefault')~='1'then SetCVar('autoLootDefault','1')end
 elseif event=='UI_ERROR_MESSAGE'and openLoot then
  if lootBlocked(code,message,ERR_INV_FULL)or lootBlocked(code,message,ERR_BAG_FULL)or lootBlocked(code,message,ERR_ITEM_MAX_COUNT)then
   if not playedInventorySound then
    playedInventorySound=true;Q.PreviewInventorySound(M.Group('bags','fastLoot').inventorySound)
   end
   showNativeLoot(true)
  elseif lootBlocked(code,message,ERR_LOOT_ROLL_PENDING)then showNativeLoot()end
 elseif event=='LOOT_BIND_CONFIRM'or event=='OPEN_MASTER_LOOT_LIST'then showNativeLoot()end
end)
local searchHooked=false
local function storageButtons(visit)
 local unified=B.Unified
 local keys=unified and unified.open and unified.frame and unified.frame.keys
 if keys then
  -- The base view keeps its key buttons bound even when Keys is folded.
  for i=1,unified.frame.keyCount or 0 do visit(keys[i],KEYRING_CONTAINER or -2)end
 end
 local bank=BankFrame and BankFrame:IsShown()
 for i=1,NUM_CONTAINER_FRAMES or 13 do
  local frame=_G['ContainerFrame'..i];local id=frame and frame:GetID()
  if frame and type(id)=='number'and id>=0 and id<=11 and frame:IsShown()and(id<=4 or bank)then
   for slot=1,frame.size or 0 do local button=_G[frame:GetName()..'Item'..slot];if button then visit(button,id)end end
  end
 end
 if bank then
  for i=1,NUM_BANKGENERIC_SLOTS or 28 do local button=_G['BankFrameItem'..i];if button then visit(button,-1)end end
 end
end
local searchHidden={}
function Q.IsSearchFiltered(button)return searchHidden[button]~=nil end
local function filterSlot(button,hidden)
 local state=searchHidden[button]
 if hidden then
  if not state then
   state={alpha=button:GetAlpha(),mouse=button:IsMouseEnabled()}
   searchHidden[button]=state
  end
  if button:GetAlpha()~=0 then button:SetAlpha(0)end
  if button:IsMouseEnabled()then button:EnableMouse(false)end
  if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(button)then GameTooltip:Hide()end
 elseif state then
  if button:GetAlpha()==0 then button:SetAlpha(state.alpha)end
  if (state.mouse==true or state.mouse==1)and not button:IsMouseEnabled()then button:EnableMouse(true)end
  searchHidden[button]=nil
 end
end
Q.SetSearchFiltered=filterSlot
local function updateUnifiedSearch(matches,bankMatches,hits)
 local unified=B.Unified
 if unified and unified.UpdateSearchResults then unified.UpdateSearchResults(matches,bankMatches,hits)end
end
local function restoreStorage()
 for button in pairs(searchHidden)do filterSlot(button,false)end
 updateUnifiedSearch()
end
local searchEvents={'BANKFRAME_OPENED','BANKFRAME_CLOSED','BAG_UPDATE','PLAYERBANKSLOTS_CHANGED','GET_ITEM_INFO_RECEIVED'}
local function listenSearch(wanted)
 if wanted==searchListening then return end
 searchListening=wanted
 for _,event in ipairs(searchEvents)do
  if wanted then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
 end
 if not wanted then
  searchAt=nil
  if not Q.IsMerchantBusy()and not closeAt then driver:SetScript('OnUpdate',nil)end
 end
end
local categoryTags={gear='equipment',mats='profession',quest='quest',consumables='consumables'}
local qualityTags={gray=0,white=1,green=2,blue=3,purple=4,rare=3,epic=4}
-- Compile once per search refresh. Plain name searches never query item
-- metadata, Gear Rack or junk rules. Filters never change sale eligibility.
function Q.StorageFilter(query)
 local words,tags={},{}
 local category,quality
 for word in query:lower():gmatch('%S+')do
  local tag=word:match('^#(%a+)$')
  if tag and categoryTags[tag]then category=categoryTags[tag]
  elseif tag and qualityTags[tag]then quality=qualityTags[tag]
  elseif tag=='bank'or tag=='bags'or tag=='set'or tag=='spare'or tag=='marked'or tag=='free'then tags[tag]=true
  else words[#words+1]=word end
 end
 local gear=(tags.set or tags.spare)and E.GearRack
 local profile
 if category then B.RefreshItemClasses();profile=E.Settings('bags')end
 return function(bag,slot)
  local bank=bag<0 and bag~=(KEYRING_CONTAINER or -2)or bag>(NUM_BAG_SLOTS or 4)
  if tags.bank and not bank or tags.bags and bank then return false end
  local link=GetContainerItemLink(bag,slot)
  if tags.free then
   return not link and not GetContainerItemInfo(bag,slot)and #words==0 and not (category or quality or tags.marked or tags.set)
  end
  if not link then return false end
  if #words>0 then
   local text=(link:match('%[(.-)%]')or link):lower()
   for _,word in ipairs(words)do
    if not text:find(word,1,true)and word~=link:match('item:(%d+)')then return false end
   end
  end
  if tags.set or tags.spare then
   if not gear then return false end
   if tags.set and not (gear.BagSetName and gear.BagSetName(link,bag,slot))then return false end
   if tags.spare and not (gear.BagItemStatus and gear.BagItemStatus(bag,slot,link)=='outside')then return false end
  end
  if not (category or quality or tags.marked)then return true end
  local id=tonumber(link:match('item:(%d+)'))
  if tags.marked and not ((B.IsMarkedVendorJunk and B.IsMarkedVendorJunk(id))or
    (B.IsMarkedDestroyJunk and B.IsMarkedDestroyJunk(id)))then return false end
  if not (category or quality)then return true end
  local name,_,q,_,_,class,_,_,loc,_,_,classID=GetItemInfo(link)
  if quality and q~=quality then return false end
  if not category then return true end
  local quest,questID,active
  if GetContainerItemQuestInfo then quest,questID,active=GetContainerItemQuestInfo(bag,slot)end
  local isQuest=yes(quest)or (tonumber(questID)or 0)>0
  local resolved=B.Classify(id,class,isQuest,profile,loc,q)
  local unified=B.Unified
  local assigned=unified and unified.AssignedCategory and unified.AssignedCategory(
   profile.unified,bag,slot,id,link,name,class,isQuest or yes(active),q,classID)
  return (assigned or resolved)==category
 end
end
searchStorage=function()
 local needle=Q.Active('search')and Q.searchBox and Q.searchBox:GetText()
 if not needle or not needle:find('%S')then listenSearch(false);restoreStorage();return end
 searchAt=nil
 listenSearch(true)
 local filter=Q.StorageFilter(needle)
 local hits={}
 local carriedMatches,bankMatches=0,0
 storageButtons(function(button,bag)
  local slot=button:GetID()
  local matches=filter(bag,slot)
  filterSlot(button,not matches)
  if matches then
   local slots=hits[bag]
   if not slots then slots={};hits[bag]=slots end
   slots[slot]=true
   if bag==(KEYRING_CONTAINER or -2)or bag>=0 and bag<=(NUM_BAG_SLOTS or 4)then carriedMatches=carriedMatches+1
   else bankMatches=bankMatches+1 end
  end
 end)
 updateUnifiedSearch(carriedMatches,bankMatches,hits)
end
local function createSearch()
 if Q.searchBox then return end
 local parent=ContainerFrame1MoneyFrame
 if not parent then return end
 local search=CreateFrame('EditBox','StormUIBagSearch',parent,'InputBoxTemplate')
 search:SetSize(120,15);search:SetPoint('TOPRIGHT',parent,'TOPRIGHT',-9,185)
 search:SetAutoFocus(false)
 C.Font(search,12,'')
 local clear=CreateFrame('Button',nil,search,'UIPanelCloseButton')
 clear:SetPoint('RIGHT',search,'RIGHT',2,0);clear:SetSize(20,20)
 E.UISearch.Attach(search,{native=true,placeholder='Search bags',clear=clear,onChange=searchStorage})
 search:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_LEFT');GameTooltip:SetText('Search bags and bank')
  GameTooltip:AddLine('Combine names, item IDs and filters. Try #bank #mats silk or #gear #blue.',1,1,1,true)
  GameTooltip:AddLine('#bags  #bank  #free  #quest  #mats  #consumables',.85,.85,.85,true)
  GameTooltip:AddLine('#gear  #set  #spare  #marked',.85,.85,.85,true)
  GameTooltip:AddLine('#gray  #white  #green  #blue  #purple',.85,.85,.85,true)
  GameTooltip:AddLine('#spare shows the same gear as the gold badge. Review items before selling.',1,.82,.4,true)
  GameTooltip:Show()
 end)
 search:SetScript('OnLeave',function(self)if GameTooltip:IsOwned(self)then GameTooltip:Hide()end end)
 search:HookScript('OnHide',function(self)
  if searchListening then self:SetText('');listenSearch(false);restoreStorage()end
 end)
 Q.searchBox=search
 if E.InventorySnapshots and E.InventorySnapshots.AttachSearch then E.InventorySnapshots.AttachSearch()end
 if not searchHooked and hooksecurefunc then
  searchHooked=true
  for _,name in ipairs({'ToggleBag','ToggleBackpack','OpenAllBags','ContainerFrame_GenerateFrame','ContainerFrame_Update'})do
   if _G[name]then hooksecurefunc(name,queueSearchRefresh)end
  end
 end
end
local fastActive,originalLootEvent,originalAutoLoot,originalControl
local function fastApply(enabled)
 if enabled==(fastActive==true)or not LootFrame then return end
 if enabled then
  originalLootEvent=LootFrame:IsEventRegistered('LOOT_OPENED')
  if not yes(originalLootEvent)then return end
  originalAutoLoot=GetCVar('autoLootDefault')
  local control=InterfaceOptionsControlsPanelAutoLootCorpse
  local label=InterfaceOptionsControlsPanelAutoLootCorpseText
  if control then
   originalControl={enabled=control:IsEnabled(),text=label and label:GetText(),alpha=label and label:GetAlpha()}
   control:SetChecked(true);control:Disable()
   if label then label:SetText('Auto Loot is managed by Storm UI');label:SetAlpha(.6)end
  end
  SetCVar('autoLootDefault','1')
  LootFrame:UnregisterEvent('LOOT_OPENED')
  for _,event in ipairs(lootEvents)do lootDriver:RegisterEvent(event)end
 else
  showNativeLoot()
  stopLootReveal()
  lootDriver:UnregisterAllEvents()
  openLoot,showingLoot,playedInventorySound=nil,nil,nil
  lootX,lootY=nil,nil
  if originalLootEvent then LootFrame:RegisterEvent('LOOT_OPENED')end
  if originalAutoLoot then SetCVar('autoLootDefault',originalAutoLoot)end
  local control=InterfaceOptionsControlsPanelAutoLootCorpse
  local label=InterfaceOptionsControlsPanelAutoLootCorpseText
  if control and originalControl then
   control:SetChecked(originalAutoLoot=='1')
   if yes(originalControl.enabled)then control:Enable()else control:Disable()end
  end
  if label and originalControl then if originalControl.text then label:SetText(originalControl.text)end;if originalControl.alpha then label:SetAlpha(originalControl.alpha)end end
  originalControl=nil
 end
 fastActive=enabled
end
function Q.ApplySettings()
 M.Initialize('bags')
 if not saleEnabled()or sale and sale.general and not Q.Active('vendorSell')then Q.StopSelling()end
 applyMerchant()
 fastApply(not not Q.Active('fastLoot'))
 if Q.Active('search')then
  createSearch()
  if Q.searchBox then Q.searchBox:Show();searchStorage()end
 elseif Q.searchBox then
  listenSearch(false);restoreStorage();Q.searchBox:SetText('');Q.searchBox:ClearFocus();Q.searchBox:Hide()
 end
 notifyMerchantIdle()
 if not Q.IsMerchantBusy()and not searchAt and not closeAt then driver:SetScript('OnUpdate',nil)end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(self,event)
 if event=='PLAYER_LOGIN'then self:UnregisterEvent(event);Q.ApplySettings()
 else queueSearchRefresh()end
end)
end
