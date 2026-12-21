-- Event-driven front end for the existing verified bag/bank transaction engine.
-- Independent dirty queues and fixed throttles; no idle inventory scans.
do
local E=EpochModsStormscion;local B=E and E.Bags
if not B then return end
local A={enabled=false,states={bags={},bank={}}};B.AutoSort=A
if E.Profiles then E.Profiles.RegisterDefaults('bags',{autoSort=true})end
local driver=CreateFrame('Frame');A.driver=driver;driver:Hide()
local bankOpen,merchantOpen=false,false;local profile,unifiedLayout;local elapsed=0;local tick
local THROTTLE,QUIET=30,.75
local VENDOR_QUIET=.1
local storages={'bags','bank'}
local busyFrames={'LootFrame','TradeFrame','MailFrame','AuctionFrame','ItemSocketingFrame'}
local hookedFrames={}
local events={'BAG_UPDATE','PLAYERBANKSLOTS_CHANGED','PLAYERBANKBAGSLOTS_CHANGED',
 'BANKFRAME_OPENED','BANKFRAME_CLOSED','ITEM_LOCK_CHANGED','CURSOR_UPDATE',
 'PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_ENTERING_WORLD',
 'LOOT_OPENED','LOOT_CLOSED','MERCHANT_SHOW','MERCHANT_CLOSED','TRADE_SHOW','TRADE_CLOSED',
 'MAIL_SHOW','MAIL_CLOSED','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED','SOCKET_INFO_CLOSE',
 'UNIT_SPELLCAST_START','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_STOP'}
local function sleep()driver:SetScript('OnUpdate',nil);driver:Hide();elapsed=0 end
local function visible(frame)
 if not frame then return false end
 if frame.IsVisible then return frame:IsVisible() end
 return frame:IsShown()
end
local function categorized()
 return B.Unified and B.Unified.Categorized()or false
end
local function automatic(s)
 if categorized()then return s.unified.autoStack~=false end
 return s.autoSort~=false
end
local function requested(key,state)
 if key=='bank' then return bankOpen and state.request end
 if state.vendorRequest or merchantOpen and state.merchantRequest then return true end
 if categorized()then return state.categoryRequest and B.Unified.open end
 return visible(state.request) and state.request:GetID()==state.bagID
end
local function interacting(allowMerchant)
 if not allowMerchant and (merchantOpen or visible(MerchantFrame))then return true end
 for _,name in ipairs(busyFrames) do
  local frame=_G[name]
  if frame and frame.IsShown and frame:IsShown() then return true end
 end
 return false
end
local function pending()
 for _,key in ipairs(storages)do
  local s=A.states[key]
  if requested(key,s) and not s.waiting then return true end
 end
 return false
end
local function wake()
 if A.enabled and not B.IsOrganizing()and pending()then driver:SetScript('OnUpdate',tick);driver:Show()
 else sleep()end
end
function A.CanRun(bank)
 if not A.enabled or not E.ModuleEnabled('bags')or not automatic(E.Settings('bags'))
  or InCombatLockdown()or UnitIsDeadOrGhost('player')or GetCursorInfo()then return false end
 if visible(StackSplitFrame)then return false end
 if bank~=nil then
  local key=bank and 'bank' or 'bags'
  if not requested(key,A.states[key]) then return false end
 end
 if UnitCastingInfo and UnitCastingInfo('player')or UnitChannelInfo and UnitChannelInfo('player')then return false end
 if B.MerchantActionsPending()then return false end
 local bagsAtMerchant=bank==false and merchantOpen and not bankOpen and A.states.bags.merchantRequest
 if bagsAtMerchant and InRepairMode and InRepairMode()then return false end
 return not interacting(bagsAtMerchant)
end
local function cancelRequest(state)
 state.request=nil;state.bagID=nil;state.vendorRequest=nil;state.merchantRequest=nil;state.waiting=nil;state.categoryRequest=nil
 state.cache=nil;state.cacheUntil=nil;state.cacheNext=nil
end
function A.ManualInput(bank)
 local state=A.states[bank and'bank'or'bags']
 if categorized()then state.manual=true;state.dirty=true end
 if not (state.request or state.vendorRequest or state.merchantRequest or state.categoryRequest)then return end
 cancelRequest(state);state.dirty=true;wake()
end
function A.CategoryOpened(bank)
 if not A.enabled or not categorized()then return end
 local state=A.states[bank and 'bank'or 'bags']
 state.manual=nil
 if not state.dirty and state.last then return end
 if bank then state.request=true else state.categoryRequest=true end
 state.changed=GetTime();state.waiting=nil
 wake()
end
local function mark(key)
 if not A.enabled then return end
 local running,isBank=B.IsOrganizing()
 if running and isBank==(key=='bank')then return end -- moves from this job
 local s=A.states[key];s.dirty=true
 -- A deliberate split must survive the BAG_UPDATE events it generates.
 -- Resume on the next open or loot session, never while dragging a stack.
 if categorized()and not s.manual and not requested(key,s)and
   (key=='bank'and bankOpen or key=='bags'and B.Unified.open)then
  A.CategoryOpened(key=='bank');return
 end
 if requested(key,s) then
  s.waiting=nil;s.changed=GetTime();s.cache=nil;s.cacheUntil=nil;s.cacheNext=nil
  wake()
 end
end
local function resume()
 if not A.enabled then return end
 for _,key in ipairs(storages)do
  local s=A.states[key];if requested(key,s) then s.waiting=nil;s.changed=GetTime()end
 end
 wake()
end
function A.VendorSaleFinished()
 if not A.enabled then return end
 local state=A.states.bags
 state.vendorRequest=true;state.dirty=true;state.changed=GetTime()
 if merchantOpen then state.merchantRequest=true end
 state.waiting=not A.CanRun(false)or nil
 wake()
end
function A.VendorActionsFinished(inventoryChanged)
 if not A.enabled then return end
 if inventoryChanged then A.VendorSaleFinished();return end
 local state=A.states.bags
 if merchantOpen and state.dirty then state.merchantRequest=true end
 if not requested('bags',state)then return end
 state.waiting=nil;state.changed=GetTime()
 wake()
end
function A.Started(bank,automatic)
 if not A.enabled then return end
 local s=A.states[bank and'bank'or'bags']
 s.last=GetTime();s.dirty=nil;s.waiting=nil;s.cache=nil;s.cacheUntil=nil;s.cacheNext=nil
 if not automatic then cancelRequest(s) end
 sleep()
end
function A.Finished(bank,success)
 if not A.enabled then return end
 local s=A.states[bank and'bank'or'bags']
 cancelRequest(s)
 if not success then s.dirty=true end
 wake()
end
tick=function(_,dt)
 elapsed=elapsed+dt;if elapsed<.1 then return end;elapsed=0
 if not A.enabled or B.IsOrganizing()then sleep();return end
 local now=GetTime();local chosen,due
 for _,key in ipairs(storages)do
  local s=A.states[key]
  if requested(key,s) and not s.waiting then
   if A.CanRun(key=='bank')then
    local vendorPass=key=='bags'and (s.vendorRequest or merchantOpen and s.merchantRequest)
    local ready=(s.changed or now)+(vendorPass and VENDOR_QUIET or QUIET)
    if not vendorPass and not categorized()then ready=math.max(ready,(s.last or -math.huge)+THROTTLE)end
    ready=math.max(ready,s.cacheNext or 0)
    if not due or ready<due then chosen=key;due=ready end
   else s.waiting=true end
  end
 end
 if not chosen then sleep();return end
 if now<due then return end
 local state=A.states[chosen]
 if state.cache then
  -- Original 3.3.5 has no guaranteed item-cache completion event. Retry
  -- only the missing GetItemInfo key, never the inventory, for at most 5s.
  if not GetItemInfo(state.cache)then
   if now>=state.cacheUntil then state.cache=nil;state.waiting=true;wake()
   else state.cacheNext=now+.5 end
   return
  end
  state.cache=nil;state.cacheNext=nil
 end
 local ok,reason,missing=B.Organize(chosen=='bank',true)
 if not ok then
  if reason=='uncached'and missing then
   state.cache=missing;state.cacheNext=now+.5;state.cacheUntil=state.cacheUntil or now+5
  else state.waiting=true;wake()end
 end
end
local function bagToggled(bagID)
 if B.Unified and B.Unified.Categorized()then return end
 -- Backpack and the All Bags binding both call ToggleBag. Native vendor
 -- and mail windows also call it through OpenBackpack while their panel is up.
 if not A.enabled or type(bagID)~='number' or bagID<0 or bagID>4 or interacting() then return end
 local state=A.states.bags
 if not state.dirty and state.last then return end
 local sorting,sortingBank=B.IsOrganizing()
 if sorting and not sortingBank then return end
 local index=IsBagOpen and IsBagOpen(bagID)
 local frame=type(index)=='number' and _G['ContainerFrame'..index]
 if not visible(frame) or frame:GetID()~=bagID then return end
 state.request=frame;state.bagID=bagID;state.changed=GetTime();state.waiting=nil
 if not hookedFrames[frame] then
  hookedFrames[frame]=true
  frame:HookScript('OnHide',function(self)
   if state.request==self then
    if state.vendorRequest or state.merchantRequest then state.request=nil;state.bagID=nil else cancelRequest(state)end
    wake()
   end
  end)
 end
 wake()
end
local bagHooked,splitHooked
function A.ApplySettings()
 local s=E.Settings('bags');local enabled=E.ModuleEnabled('bags')and automatic(s)
 local unified=categorized()and 'categories'or s.unified and s.unified.enabled==true or false
 bankOpen=BankFrame and BankFrame.IsShown and BankFrame:IsShown()or false
 merchantOpen=MerchantFrame and MerchantFrame:IsShown()or false
 if profile~=s or not enabled or unifiedLayout~=unified then
  for _,key in ipairs(storages)do local state=A.states[key];cancelRequest(state);state.dirty=nil;state.changed=nil;state.last=nil end
 end
 profile=s;unifiedLayout=unified;A.enabled=enabled
 if enabled and not bagHooked and type(ToggleBag)=='function' then
  hooksecurefunc('ToggleBag',bagToggled);bagHooked=true
 end
 if enabled and not splitHooked and StackSplitFrame and StackSplitFrame.HookScript then
  StackSplitFrame:HookScript('OnHide',resume);splitHooked=true
 end
 for _,event in ipairs(events)do if enabled then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end end
 if enabled and categorized()then
  if B.Unified.open then A.CategoryOpened(false)end
  if bankOpen then A.CategoryOpened(true)end
 end
 wake()
end
local prior=B.ApplySettings
B.ApplySettings=function(...)local result,message=prior(...);A.ApplySettings();return result,message end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_LOGIN'then A.ApplySettings();return end
 if not A.enabled then return end
 if event=='BANKFRAME_OPENED'then
  bankOpen=true
  local state=A.states.bank;state.manual=nil;state.request=true;state.changed=GetTime();state.waiting=nil
  wake()
 elseif event=='BANKFRAME_CLOSED'then bankOpen=false;cancelRequest(A.states.bank);wake()
 elseif event=='BAG_UPDATE'then
  if type(unit)=='number'and unit>=0 and unit<=4 then mark('bags')
  elseif type(unit)=='number'and(unit==-1 or unit>=5 and unit<=11)then mark('bank')end
 elseif event=='PLAYERBANKSLOTS_CHANGED'or event=='PLAYERBANKBAGSLOTS_CHANGED'then mark('bank')
 elseif event=='LOOT_CLOSED'then
  if categorized()and B.Unified.open then A.CategoryOpened(false)end
  resume()
 elseif event=='MERCHANT_SHOW'then
  merchantOpen=true
  local state=A.states.bags
  if state.dirty or not state.last then state.merchantRequest=true end
  resume()
 elseif event=='MERCHANT_CLOSED'then
  merchantOpen=false;A.states.bags.merchantRequest=nil;resume()
 elseif event=='PLAYER_ENTERING_WORLD'then
  merchantOpen=false;A.states.bags.merchantRequest=nil;mark('bags');resume()
 elseif event:find('^UNIT_')then if unit=='player'then resume()end
 else resume()end
end)
end
