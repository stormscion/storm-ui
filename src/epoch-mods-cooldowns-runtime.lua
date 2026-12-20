-- Explicit allowlist: no global Cooldown hook or inventory/WA frame traversal.
do
local E=EpochModsStormscion;local D=E.Cooldowns
local liveEvents={'ADDON_LOADED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD','PLAYER_LEAVING_WORLD','ACTIONBAR_UPDATE_COOLDOWN',
 'SPELL_UPDATE_COOLDOWN','ACTIONBAR_SLOT_CHANGED','UPDATE_BONUS_ACTIONBAR','UPDATE_SHAPESHIFT_FORM',
 'ACTIONBAR_PAGE_CHANGED','UPDATE_MACROS','UPDATE_SHAPESHIFT_FORMS','PET_BAR_UPDATE','UNIT_PET',
 'PET_BAR_UPDATE_COOLDOWN','BAG_UPDATE_COOLDOWN','PLAYER_EQUIPMENT_CHANGED'}
local listening=false
local function listen(active)
 if listening==active then return end
 listening=active
 for _,event in ipairs(liveEvents)do
  if active then D.driver:RegisterEvent(event)else D.driver:UnregisterEvent(event)end
 end
end
local readyEnabled,readySuspended,readyTimer,readyAt
local readyPending={}
local gcdSampleAt,gcdStart,gcdDuration
local function queueRefresh()
 D.refreshPending=true;D.Wake()
end
local function clearReadyDeadline(r)
 readyPending[r]=nil
 if readyAt and not next(readyPending)then readyAt=nil;readyTimer.Clear()end
end
local function hideReadyFlash(r)
 if r.readyFlash:IsShown()then r.readyFade:Stop();r.readyFlash:Hide()end
end
local function resetReadyEffects()
 for r in pairs(readyPending)do readyPending[r]=nil end
 if readyAt then readyAt=nil;readyTimer.Clear()end
 gcdSampleAt=nil
 for _,r in pairs(D.records)do if r.readyFlash then hideReadyFlash(r)end end
end
local function bindReadyFlash(r)
 if not readyEnabled or r.readyFlash or r.scope~='actions'or r.kind=='native' then return end
 if InCombatLockdown()then D.pending=true;return end
 local overlay=CreateFrame('Frame',nil,r.button)
 overlay:SetAllPoints(r.cd);overlay:SetFrameLevel(r.cd:GetFrameLevel()+1);overlay:EnableMouse(false)
 local flash=overlay:CreateTexture(nil,'OVERLAY')
 flash:SetAllPoints(overlay)
 flash:SetTexture('Interface\\Buttons\\ButtonHilight-Square')
 flash:SetBlendMode('ADD');flash:SetVertexColor(1,.86,.62);flash:SetAlpha(.32);flash:Hide()
 local fade=flash:CreateAnimationGroup()
 local alpha=fade:CreateAnimation('Alpha')
 alpha:SetChange(-.32);alpha:SetDuration(.32);alpha:SetSmoothing('OUT')
 fade:SetScript('OnFinished',function()flash:Hide()end)
 r.readyFlash,r.readyFade=flash,fade
 r.button:HookScript('OnHide',function()clearReadyDeadline(r);hideReadyFlash(r)end)
 r.button:HookScript('OnShow',function()if readyEnabled then queueRefresh()end end)
end
local function scheduleReadyCheck(expires)
 if readyAt and readyAt<=expires then return end
 readyTimer=readyTimer or E.ClientCompat.NewTimer(D.driver)
 readyAt=expires
 readyTimer.Schedule(math.max(.01,expires-GetTime()),D.CheckReadyActions)
end
local function readyIdentity(r,action)
 if r.kind=='action'and action and GetActionInfo then
  local kind,id,subtype=GetActionInfo(action)
  if not kind or not id or id==0 then return end
  if kind=='macro'then
   local spell,rank,spellID,item,link
   if GetMacroSpell then spell,rank,spellID=GetMacroSpell(id)end
   if not spell and GetMacroItem then item,link=GetMacroItem(id)end
   local target=spellID or spell or link or item or (GetActionTexture and GetActionTexture(action))
   return kind,id,GetMacroBody and GetMacroBody(id),target,rank
  end
  return kind,id,subtype
 elseif r.kind=='pet'and GetPetActionInfo then
  local name,rank,texture,isToken=GetPetActionInfo(r.index)
  local pet=UnitGUID('pet')
  if pet and name and not isToken then return name,pet,rank,texture end
 elseif r.kind=='stance'and GetShapeshiftFormInfo then
  local icon,name,_,_,spell=GetShapeshiftFormInfo(r.index)
  if icon then return icon,name,spell end
 end
end
local function isGlobalCooldown(start,duration,now)
 -- The short-duration guard also covers clients that leave the GCD spell query empty.
 if duration<=1.5 then return true end
 if gcdSampleAt~=now then
  gcdSampleAt=now;gcdStart,gcdDuration=nil,nil
  if GetSpellCooldown then gcdStart,gcdDuration=GetSpellCooldown(61304)end
 end
 return gcdStart and gcdDuration and gcdDuration>0 and math.abs(start-gcdStart)<.01 and math.abs(duration-gcdDuration)<.01
end
local function observeReady(r,action,start,duration,enable)
 if not readyEnabled or readySuspended or not r.readyFlash then return end
 local tracked=readyPending[r]
 if not tracked and (not duration or duration<=1.5)and not r.readyFlash:IsShown()then return end
 local kind,id,detail,target,rank=readyIdentity(r,action)
 if not kind or not r.button:IsVisible()or enable==0 or enable==false or not start or not duration then
  clearReadyDeadline(r);hideReadyFlash(r);return
 end
 if r.readySlot~=action or r.readyKind~=kind or r.readyID~=id or r.readyDetail~=detail
  or r.readyTarget~=target or r.readyRank~=rank then
  clearReadyDeadline(r);hideReadyFlash(r);tracked=nil
  r.readySlot,r.readyKind,r.readyID,r.readyDetail,r.readyTarget,r.readyRank=action,kind,id,detail,target,rank
 end
 local now=GetTime()
 local expires=start+duration
 if start>0 and duration>0 and expires>now then
  hideReadyFlash(r)
  if isGlobalCooldown(start,duration,now)then clearReadyDeadline(r)
  else readyPending[r]=expires;scheduleReadyCheck(expires)end
 elseif tracked then
  clearReadyDeadline(r)
  -- A reset before the deadline, a stale timer, or a replacement interval cannot certify completion.
  if now>=tracked and now<=tracked+.35 and (duration==0 or start>0 and duration>1.5 and math.abs(expires-tracked)<.01)then
   if not (E.ReducedMotion and E.ReducedMotion())then r.readyFlash:Show();r.readyFade:Play()end
  end
 end
end
function D.CheckReadyActions()
 readyAt=nil
 local now=GetTime()
 for r,expires in pairs(readyPending)do
  if now>=expires then D.Query(r)else scheduleReadyCheck(expires)end
 end
end
local function cooldown(button,name)return button and(button.cooldown or button.Cooldown or name and _G[name..'Cooldown'])end
local function bind(button,name,scope,kind,index,old)
 local cd=cooldown(button,name);if not cd then return end
 local r=D.RegisterPreview(button,cd,scope,old)
 if r then r.kind=kind;r.index=index;bindReadyFlash(r)end
 return r
end
local function menuItem(r)
 local rack=ItemRack;local item=rack and rack.Menu and rack.Menu[r.index]
 return rack and(rack.menuOpen or 20)<20 and item and tonumber(tostring(item):match('^(%d+)'))
end
function D.Query(r)
 if r.preview or r.scope=='nameplates'then return end
 local start,duration,enable,action
 if r.kind=='action'then
  action=r.button.action
  if not action and ActionButton_GetPagedID then local ok,value=pcall(ActionButton_GetPagedID,r.button);if ok then action=value end end
  if action and GetActionCooldown then start,duration,enable=GetActionCooldown(action)end
 elseif r.kind=='pet'and GetPetActionCooldown then start,duration,enable=GetPetActionCooldown(r.index)
 elseif r.kind=='stance'and GetShapeshiftFormCooldown then start,duration,enable=GetShapeshiftFormCooldown(r.index)
 elseif r.kind=='inventory'and GetInventoryItemCooldown then start,duration,enable=GetInventoryItemCooldown('player',r.index)
 elseif r.kind=='menu'then
  local item=menuItem(r);r.excluded=not item
  if item and GetItemCooldown then start,duration,enable=GetItemCooldown(item)else D.Restore(r);return end
 elseif r.kind=='flyout'then
  local location=r.button.location
  r.excluded=type(location)~='number'or location>=(PDFITEMFLYOUT_FIRST_SPECIAL_LOCATION or 100000)
  if r.excluded then D.Restore(r);return end
  if EquipmentManager_GetItemInfoByLocation then
   local _,_,_,_,_,_,_,_,s,d,e=EquipmentManager_GetItemInfoByLocation(location);start,duration,enable=s,d,e
  end
 end
 observeReady(r,action,start,duration,enable)
 if start~=nil then D.Capture(r,start,duration,enable)elseif D.Enabled()then D.Style(r);D.Paint(r,GetTime())end
end
local function hook(table,key,fn)
 if type(table[key])~='function'then return end
 D.hooks[table]=D.hooks[table]or{};if D.hooks[table][key]then return end
 hooksecurefunc(table,key,fn);D.hooks[table][key]=true
end
function D.DiscoverItemRack(scope)
 if not ItemRack or not D.Enabled()then return end
 if scope~='menu'then for i=1,19 do local name='ItemRackButton'..i;local r=bind(_G[name],name,'equipment','inventory',i,_G[name..'Time']);if r then D.Query(r)end end end
 if scope~='inventory'then for i=1,40 do local name='ItemRackMenu'..i;local r=bind(_G[name],name,'equipment','menu',i,_G[name..'Time']);if r then D.Query(r)end end end
 for _,key in ipairs({'UpdateButtonCooldowns','UpdateMenuCooldowns','BuildMenu','CreateMenuButton','InitButtons','UpdateButtons','AddButton','ConstructLayout'})do
  local part=key=='UpdateButtonCooldowns'and'inventory'or key=='UpdateMenuCooldowns'and'menu'or nil
  hook(ItemRack,key,function()D.DiscoverItemRack(part)end)
 end
end
function D.RegisterDetachedAction(button)
 if not D.loggedIn or not D.Enabled() then return end
 local r=bind(button,button:GetName(),'actions','action')
 if r then D.Query(r)end
end
function D.Discover()
 if not D.loggedIn or not D.Enabled()then return end
 local prefixes={'ActionButton','MultiBarBottomLeftButton','MultiBarBottomRightButton','MultiBarRightButton','MultiBarLeftButton','BonusActionButton','PossessButton','MultiCastActionButton','VehicleMenuBarActionButton'}
 for _,prefix in ipairs(prefixes)do for i=1,12 do local name=prefix..i;local native=prefix=='PossessButton'or prefix=='MultiCastActionButton'or prefix=='VehicleMenuBarActionButton';bind(_G[name],name,'actions',native and'native'or'action',i)end end
 local pages=E.Interface and E.Interface.ActionPages
 if pages then for _,button in ipairs(pages.buttons)do D.RegisterDetachedAction(button)end end
 for i=1,10 do local name='PetActionButton'..i;bind(_G[name],name,'actions','pet',i);name='ShapeshiftButton'..i;bind(_G[name],name,'actions','stance',i)end
 for _,slot in ipairs({'Head','Neck','Shoulder','Back','Chest','Shirt','Tabard','Wrist','Hands','Waist','Legs','Feet','Finger0','Finger1','Trinket0','Trinket1','MainHand','SecondaryHand','Ranged'})do
  local name='Character'..slot..'Slot';local b=_G[name];if b then bind(b,name,'equipment','inventory',b:GetID())end
 end
 hook(_G,'PaperDollItemSlotButton_Update',function(b)
  if not D.Enabled()or not b or not b.GetName then return end
  local name=b:GetName()
  if name and name:match('^Character%a+%d*Slot$')then
   local r=bind(b,name,'equipment','inventory',b:GetID());if r then D.Query(r)end
  end
 end)
 hook(_G,'PaperDollFrameItemFlyout_DisplayButton',function(b)
  if D.Enabled()and b and b.GetName then local r=bind(b,b:GetName(),'equipment','flyout');if r then D.Query(r)end end
 end)
 D.DiscoverItemRack()
end
function D.Refresh()
 for _,r in pairs(D.records)do if not r.preview then D.Query(r)end end
end
local styles
local function updateTextStyle(cfg)
 local nextStyle={cfg.textSize,cfg.fit and 1 or 0,cfg.format,cfg.decimals and 1 or 0,cfg.colorByExpiry and 1 or 0,
  E.GetUIFontPath(),unpack(cfg.soonColor)}
 for _,color in ipairs({cfg.shortColor,cfg.longColor})do
  for i=1,3 do nextStyle[#nextStyle+1]=color[i]end
 end
 for i,value in ipairs(nextStyle)do
  if not styles or value~=styles[i]then
   styles=nextStyle;D.generation=D.generation+1;return true
  end
 end
 return false
end
function D.ApplySettings()
 D.cfg=D.Settings();D.failed=nil
 D.cfg.textSize=math.max(6,math.min(40,tonumber(D.cfg.textSize)or 18))
 local changed=D.CompilePolicy(D.cfg)
 local textChanged=updateTextStyle(D.cfg)
 if not D.loggedIn then return end
 local before=D.liveEnabled
 local active=D.Enabled()
 local wasReady=readyEnabled
 readyEnabled=active and D.cfg.actionReadyFlash~=false
 if wasReady and not readyEnabled then readySuspended=nil;resetReadyEffects()end
 D.liveEnabled=active
 listen(active)
 if not active then
  D.pending,D.refreshPending=nil,nil
  if before then
   D.Preview(false)
   for _,r in pairs(D.records)do D.Restore(r);r.start,r.duration,r.expires,r.pausedRemaining=0,0,0,nil end
   D.driver:SetScript('OnUpdate',nil)
  end
 elseif not before or readyEnabled and not wasReady then D.Discover();D.Refresh()
 else
  local now=GetTime()
  for _,r in pairs(D.records)do
   if not r.excluded and (changed[r.scope] or textChanged and D.Policy(r.scope).text)then D.Style(r);D.Paint(r,now)end
  end
 end
 if (changed.playerBuffs or changed.playerDebuffs or textChanged) and E.PlayerAuras and E.PlayerAuras.RefreshTimerPresentation then
  E.PlayerAuras.RefreshTimerPresentation(changed,textChanged)
 end
 if changed.nativeAuras and E.Interface and E.Interface.RefreshStockAuraSwipes then E.Interface.RefreshStockAuraSwipes()end
 if (before~=active or changed.rings) and E.RadialRings and E.RadialRings.RefreshTimerPresentation then
  E.RadialRings.RefreshTimerPresentation()
 end
 if (changed.trinkets or textChanged and D.Policy('trinkets').text) and E.ItemRackIntegration and E.ItemRackIntegration.RefreshTimerPresentation then
  E.ItemRackIntegration.RefreshTimerPresentation()
 end
 if (changed.groupBuffs or changed.groupFrames or textChanged and (D.Policy('groupBuffs').text or D.Policy('groupFrames').text))
  and E.GroupFrames and E.GroupFrames.RefreshTimerPresentation then
  E.GroupFrames.RefreshTimerPresentation()
 end
 return true
end
function D.Preview(value)
 if value==false then
  D.previewUntil=nil;if D.preview then D.preview:Hide()end
  if D.samples then for _,r in ipairs(D.samples)do D.Restore(r)end end
  return false
 end
 if not D.Enabled()or InCombatLockdown()then return false end
 if not D.preview then
  local f=CreateFrame('Frame',nil,UIParent);D.preview=f;f:SetSize(280,100);f:SetPoint('CENTER',UIParent,'CENTER',0,220);f:SetFrameStrata('DIALOG');f:EnableMouse(false)
  f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12});f:SetBackdropColor(.04,.05,.07,.9)
  D.samples={}
  local textures={'Spell_Holy_PowerWordShield','INV_Misc_PocketWatch_01','Spell_Shadow_ShadowWordPain'}
  for i,scope in ipairs({'actions','equipment','nameplates'})do
   local b=CreateFrame('Frame',nil,f);b:SetSize(36,36);b:SetPoint('TOPLEFT',f,'TOPLEFT',26+(i-1)*88,-16)
   local art=b:CreateTexture(nil,'BACKGROUND');art:SetAllPoints(b);art:SetTexture('Interface\\Icons\\'..textures[i])
   local cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate');cd:SetAllPoints(b)
   local label=f:CreateFontString(nil,'OVERLAY');label:SetFont(E.GetUIFontPath(),10,'');label:SetPoint('TOP',b,'BOTTOM',0,-8);label:SetText(({'Actions','Equipment','Nameplates'})[i])
   D.samples[i]=D.RegisterPreview(b,cd,scope,nil,true);D.samples[i].hover=true
  end
 end
 D.preview:Show();D.previewUntil=GetTime()+10
 for i,r in ipairs(D.samples)do r.cd:Show();r.cd:SetCooldown(GetTime(),({2.5,12,120})[i])end
 D.Wake();return true
end
function D.Fail(err)
 D.failed=tostring(err);D.previewUntil=nil
 D.liveEnabled,D.pending,D.refreshPending=false,nil,nil
 readyEnabled,readySuspended=false,nil;resetReadyEffects()
 listen(false)
 if D.preview then D.preview:Hide()end
 for _,r in pairs(D.records)do D.Restore(r)end
 D.driver:SetScript('OnUpdate',nil);E.Print('Cooldowns: '..D.failed);return false
end
-- Native setters paint immediately. Traffic from related native events needs
-- only one fallback pass before the next timer update.
D.driver:RegisterEvent('PLAYER_LOGIN')
D.driver:SetScript('OnEvent',function(self,event,unit)
 if event=='PLAYER_LOGIN'then self:UnregisterEvent(event);D.loggedIn=true;D.ApplySettings();return end
 if not D.loggedIn or not D.Enabled()then return end
 if event=='UNIT_PET'and unit~='player'then return end
 if event=='PLAYER_REGEN_ENABLED'and not D.pending then return end
 if event=='PLAYER_LEAVING_WORLD'then readySuspended=true;resetReadyEffects();return end
 if event=='PLAYER_ENTERING_WORLD'then readySuspended=nil;resetReadyEffects()end
 if event=='ADDON_LOADED'or event=='PLAYER_ENTERING_WORLD'or event=='PLAYER_REGEN_ENABLED'then
  D.pending,D.refreshPending=nil,nil
  D.Discover();D.Refresh()
 else queueRefresh()end
end)
for _,name in ipairs({'ApplySettings','Tick','Discover','DiscoverItemRack','Refresh','Capture','Preview','HandleNameplate','CheckReadyActions'})do
 local fn=D[name];D[name]=function(...)local ok,a,b=pcall(fn,...);if not ok then return D.Fail(a)end;return a,b end
end
end
