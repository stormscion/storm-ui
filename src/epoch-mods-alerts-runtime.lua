do
local E=EpochModsStormscion;local A=E.Alerts
local nativeEvents={'UNIT_AURA','COMBAT_LOG_EVENT_UNFILTERED','PLAYER_ENTERING_WORLD'}
local resourceEvents={'UNIT_FLAGS','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE','PLAYER_ALIVE','PLAYER_UNGHOST','PLAYER_DEAD'}
local combatEvents={'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED'}
local potionEvents={'BAG_UPDATE','BAG_UPDATE_COOLDOWN','SPELL_UPDATE_COOLDOWN'}
local healthEvents={'UNIT_HEALTH','UNIT_MAXHEALTH'}
local manaEvents={'UNIT_MANA','UNIT_MAXMANA'}
local formEvents={'UNIT_DISPLAYPOWER','UPDATE_SHAPESHIFT_FORM'}
local powerEvents={'UNIT_ENERGY','UNIT_MAXENERGY','UNIT_RAGE','UNIT_MAXRAGE','UNIT_FOCUS','UNIT_MAXFOCUS',
 'UNIT_RUNIC_POWER','UNIT_MAXRUNIC_POWER'}
local manaObserver,nextManaCheck,manaSettleUntil
local function observePotionLog(timestamp,event,...)
 if event~='SPELL_CAST_SUCCESS'and event~='SPELL_ENERGIZE'then return end
 local source,_,_,spell=A.ParseControlLog(timestamp,event,...)
 if source then A.ObserveManaPotion(spell,source)end
end
local function sampleMana()
 local now=GetTime()
 if now<nextManaCheck then return end
 nextManaCheck=now+.5
 A.CheckLow(false,true)
end
function A.WatchMana(eligible,fighting,fromWatch,retryAt)
 if not manaObserver then return end
 local now=GetTime()
 if eligible and not fighting and not fromWatch then
  manaSettleUntil=math.max(manaSettleUntil or 0,now+1,(retryAt or now)+.5)
 end
 if eligible and (fighting or manaSettleUntil and now<manaSettleUntil)then
  if not nextManaCheck then
   nextManaCheck=now+.5
   manaObserver:SetScript('OnUpdate',sampleMana)
  end
 elseif nextManaCheck then
  nextManaCheck,manaSettleUntil=nil,nil
  manaObserver:SetScript('OnUpdate',nil)
 end
end
function A.ConfigureResourceEvents()
 local low=A.cfg and A.cfg.low
 local enabled=low and low.enabled and E.ModuleEnabled('alerts')and not A.failed and not A.waiting
 local mana=enabled and low.resource~=2 and low.resource~=3
 local function watch(events,wanted)
  for _,event in ipairs(events)do
   if wanted then A.driver:RegisterEvent(event)else A.driver:UnregisterEvent(event)end
  end
 end
 watch(resourceEvents,enabled)
 watch(combatEvents,enabled and (mana or low.combatOnly))
 watch(potionEvents,enabled and (mana or low.requirePotion))
 watch(healthEvents,enabled and low.resource==2)
 watch(manaEvents,mana or enabled and low.resource==3)
 watch(formEvents,mana or enabled and low.resource==3)
 watch(powerEvents,enabled and low.resource==3)
 if mana and not manaObserver then
  -- Cast announcements have their own registrations on the shared driver.
  manaObserver=CreateFrame('Frame')
  manaObserver:SetScript('OnEvent',function(_,event,...)
   if event=='BAG_UPDATE'then A.RefreshManaPotionSpells();return end
   if event=='COMBAT_LOG_EVENT_UNFILTERED'then
    if select('#',...)==0 and CombatLogGetCurrentEventInfo then observePotionLog(CombatLogGetCurrentEventInfo())
    else observePotionLog(...)end
    return
   end
   local unit,_,rank,_,id=...
   if unit~='player'then return end
   if event=='UNIT_SPELLCAST_SUCCEEDED'then A.ObserveManaPotion(type(rank)=='number'and rank or id)end
   A.CheckLow(true)
  end)
 end
 if manaObserver then
  manaObserver:UnregisterAllEvents()
  if mana then
   A.RefreshManaPotionSpells()
   manaObserver:RegisterEvent('UNIT_SPELLCAST_START')
   manaObserver:RegisterEvent('UNIT_SPELLCAST_CHANNEL_START')
   manaObserver:RegisterEvent('UNIT_SPELLCAST_SUCCEEDED')
   manaObserver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
   manaObserver:RegisterEvent('BAG_UPDATE')
  else A.WatchMana(false);A.ClearManaPotion()end
 end
end
-- Additional interrupt ranks verified in Epoch's Spell and SpellDuration DBCs.
local epochLockouts={
 [1767]=5,[1768]=5,[1769]=5,[38768]=5,[11978]=6, -- Kick
 [1671]=6,[1672]=6,[29704]=6,[6554]=4,[19244]=5, -- Shield Bash, Pummel, Spell Lock
 [8042]=2,[8044]=2,[8045]=2,[8046]=2,[10412]=2,[10413]=2,[10414]=2,[25454]=2, -- Earth Shock
}
local function parseInterrupt(_,...)
 local _,dest,_,id,name,interrupted,_,school=A.ParseControlLog(...)
 return dest,id,name,interrupted,school
end
local function installInterruptTracking(engine,tracker)
 local compat,api,data=engine.Compat,engine.API.C_LossOfControl,engine.Data
 local getEffect=api.GetActiveLossOfControlData
 api.GetActiveLossOfControlData=function(index)
  local effect=getEffect(index)
  if effect and effect.locType=='SCHOOL_INTERRUPT'and effect.duration==0 then effect.timeRemaining=nil end
  return effect
 end
 compat.ParseSpellInterrupt=parseInterrupt
 function tracker:ProcessCombatLogEvent(...)
  if select(2,...)~='SPELL_INTERRUPT'then return end
  local dest,id,name,interrupted,school=compat:ParseSpellInterrupt(...)
  if not dest or dest~=self.guid or type(id)~='number' or id<=0 then return end
  local kind='SCHOOL_INTERRUPT'
  local mode=self.db.displayTypeByKind[kind] or data.DisplayType.Full
  if mode==data.DisplayType.None then return end
  local duration=tonumber(self.db.customInterrupts[id]) or epochLockouts[id] or data.INTERRUPT_LOCKOUT[id] or 0
  if duration<=0 then
   duration=0
   if self.db.logUnknown then engine.Log(('Unknown interrupt: %s (%d)'):format(name or 'Unknown',id))end
  end
  local effectID=type(interrupted)=='number'and interrupted>0 and interrupted or id
  local _,icon=compat:GetSpellInfo(id)
  if not icon and effectID~=id then _,icon=compat:GetSpellInfo(effectID)end
  local now=GetTime()
  A.interruptMeta={id=effectID,source=id,name=name,time=now}
  local priority=self.db.priorityByKind[kind] or data.PRIORITY[kind]
  local schoolMask=type(school)=='number'and school>0 and school or nil
  local added=api.AddLossOfControlEffect(effectID,kind,icon or compat.FALLBACK_ICON,duration,
   now+(duration>0 and duration or 1.3),priority,mode,schoolMask)
  if added then engine.Dispatcher:FireEvent('LOSS_OF_CONTROL_ADDED')end
  engine.Dispatcher:FireEvent('LOSS_OF_CONTROL_UPDATE')
 end
 function tracker:COMBAT_LOG_EVENT_UNFILTERED(...)
  if not self.db.enabled then return end
  if select('#',...)==0 and CombatLogGetCurrentEventInfo then
   return self:ProcessCombatLogEvent(CombatLogGetCurrentEventInfo())
  end
  return self:ProcessCombatLogEvent(...)
 end
end
local function fonts()
 local c=A.engine.Modules.LossOfControlFrameMixin;local f=c.frame
 for _,fs in ipairs({f.AbilityName,f.TimeLeft.NumberText,f.TimeLeft.SecondsText})do local _,size,flags=fs:GetFont();fs:SetFont(E.GetUIFontPath(),size,flags or'OUTLINE')end
end
local function initialize()
 if A.controller and A.tracker then return end
 local engine=A.engine or A.CreateEngine();A.engine=engine;engine.Settings=A.cfg.loc
 local c,t=engine.Modules.LossOfControlFrameMixin,engine.Modules.LossOfControlTracker
 if not t.frame then t:Init()end;if not c.frame then c:OnLoad()end;fonts()
 -- Reuse TimeLeft's existing foreground frame. The extra pooled text region
 -- leaves native text anchors/fonts/animations untouched for instant reversal.
 local nativeTime=c.SetTimeLeft
 c.SetTimeLeft=function(self,remaining)
  nativeTime(self,remaining)
  local f=self.frame;local label=f.stormIconTime
  if self.db.showStatusText==false and remaining and remaining>0 then
   if not label then
    label=f.TimeLeft:CreateFontString(nil,'OVERLAY');f.stormIconTime=label
    label:SetPoint('CENTER',f.Icon,'CENTER',0,0)
    label:SetFont(E.GetUIFontPath(),18,'OUTLINE');label:SetShadowColor(0,0,0,1);label:SetShadowOffset(1,-1)
   end
   local text=remaining<1 and string.format('%.1f',remaining)or tostring(math.ceil(remaining))
   if label.stormValue~=text then label:SetText(text);label.stormValue=text end
   label:Show()
  elseif label then label:Hide();label.stormValue=nil end
 end
 local nativeSetup=c.SetUpDisplay
 c.SetUpDisplay=function(self,...)
  nativeSetup(self,...)
  local f=self.frame;local iconOnly=self.db.showStatusText==false
  if iconOnly then
   f.AbilityName:Hide();f.TimeLeft.NumberText:Hide();f.TimeLeft.SecondsText:Hide()
   f.Icon:ClearAllPoints();f.Icon:SetPoint('CENTER',f,'CENTER',0,0)
  else
   f.AbilityName:Show();f.TimeLeft.NumberText:Show();f.TimeLeft.SecondsText:Show()
   if f.stormIconTime then f.stormIconTime:Hide()end
  end
 end
 local display=c.UpdateDisplay
 c.UpdateDisplay=function(self,...)
  if not A.VisualActive()then self:DisableUpdate();self.frame:Hide();return end
  return display(self,...)
 end
 local enableUpdate=c.EnableUpdate
 c.EnableUpdate=function(self,...)
  if not self.staticLayoutSample then return enableUpdate(self,...)end
 end
 installInterruptTracking(engine,t)
 for _,method in ipairs({'UNIT_AURA','COMBAT_LOG_EVENT_UNFILTERED','PLAYER_ENTERING_WORLD'})do
  local fn=t[method];t[method]=function(self,...)local ok,a=pcall(fn,self,...);if not ok then return A.Fail(a)end;return a end
 end
 local update=c.OnUpdate
 c.OnUpdate=function(self,...)local ok,a=pcall(update,self,...);if not ok then return A.Fail(a)end;return a end
 engine.Dispatcher:RegisterEvent('LOSS_OF_CONTROL_ADDED',A,'OnEffects')
 engine.Dispatcher:RegisterEvent('LOSS_OF_CONTROL_UPDATE',A,'OnEffects')
 local remove=engine.API.C_LossOfControl.RemoveExpiredEffects
 engine.API.C_LossOfControl.RemoveExpiredEffects=function()local changed=remove();if changed then A.OnEffects()end;return changed end
 A.tracker=t;A.controller=c
end
local function configureEvents()
 local on=E.ModuleEnabled('alerts')and not A.failed
 local detect=on and(A.cfg.loc.enabled~=false or A.cfg.ccEnabled)
 local t,c=A.tracker,A.controller
 t.frame:UnregisterAllEvents()
 if detect then for _,event in ipairs(nativeEvents)do t.frame:RegisterEvent(event)end end
 -- Scanner needs to remain active if only announcement rules are enabled.
 local scan={};for k,v in pairs(A.cfg.loc)do scan[k]=v end;scan.enabled=detect
 scan.customAuras=A.Copy(scan.customAuras);scan.customInterrupts=A.Copy(scan.customInterrupts)
 t.db=scan
 c.db=A.cfg.loc;A.engine.Settings=A.cfg.loc
 A.ConfigureOutgoing()
 A.ConfigureCastAnnouncements()
 A.ConfigureResourceEvents()
end
function A.Set(path,value)
 local c=E.CPA
 if c.Set then c.Set('alerts',path,value)
 else
  local target=A.Settings();local keys={};for key in path:gmatch('[^.]+')do keys[#keys+1]=key end
  for i=1,#keys-1 do target[keys[i]]=target[keys[i]]or{};target=target[keys[i]]end
  target[keys[#keys]]=A.Copy(value)
 end
 if (path:find('^announcements%.')or path:find('^outgoing%.')or path:find('^routing%.')or path:find('^casts%.'))
  and A.settingsChangeKind~='full'then A.settingsChangeKind='announcements'
 else A.settingsChangeKind='full'end
 return true
end
function A.ApplySettings()
 if not A.loggedIn then return false,'Waiting for player login.'end
 local want=E.ModuleEnabled('alerts')
 local announcementsOnly=A.settingsChangeKind=='announcements';A.settingsChangeKind=nil
 if announcementsOnly and A.tracker and A.controller and not A.failed and not A.waiting then
  -- Chat routing must not suspend, rebuild or clear the active LoC display.
  A.cfg=A.Settings();A.Compile();configureEvents();A.ReconcileLegacyInterrupt()
  A.OnEffects(nil,nil,true);A.CheckLow(true);A.controller:UpdateDisplay(false)
  return true
 end
 local previewUntil=A.previewUntil;if previewUntil then A.Preview(false)end
 A.failed=nil;A.cfg=A.Settings()
 if not want and not A.controller then return true end
 A.Compile();initialize()
 -- Pause the original only once the replacement frame is safely constructed.
 if want then local ok,message=A.AcquireNative();if not ok then
  A.tracker.frame:UnregisterAllEvents();A.controller:DisableUpdate();A.controller.frame:Hide()
  A.waiting=message;A.ConfigureOutgoing();A.ConfigureCastAnnouncements();A.ConfigureResourceEvents()
  A.retryElapsed=0;A.retryAttempts=0
  A.driver:SetScript('OnUpdate',A.Retry);return false,message
 end else A.ReleaseNative()end
 A.waiting=nil;configureEvents();A.ReconcileLegacyInterrupt()
 if not A.tracker.db.enabled then A.engine.API.C_LossOfControl.ClearAll();wipe(A.tracker.activeSpells);wipe(A.tracker.trackedExpires);wipe(A.tracker.trackedTypes);wipe(A.effects)
 else for id in pairs(A.tracker.trackedExpires)do A.tracker.trackedExpires[id]=false end end
 -- Category changes apply to already active effects, including lockouts which
 -- cannot be reconstructed from UNIT_AURA. Preserve their original expiry.
 local api=A.engine.API.C_LossOfControl
 for index=api.GetActiveLossOfControlDataCount(),1,-1 do local d=api.GetActiveLossOfControlData(index)
  local mode=A.cfg.loc.displayTypeByKind[d.locType]
  if mode==0 then api.RemoveBySpellID(d.spellID)elseif mode then d.displayType=mode end
 end
 A.baseline=true
 if A.tracker.db.enabled then A.tracker:PlayerAuraUpdate()end
 A.baseline=nil;A.OnEffects(nil,nil,true);A.CheckLow(true)
 A.controller:ApplyVisualOptions();A.controller:ApplyPosition();A.controller:UpdateDisplay(false)
 if previewUntil and previewUntil>GetTime()then A.Preview(true);A.previewUntil=previewUntil end
 if not A.previewUntil and(A.controller.frame.isUpdating or not api.HasTimedEffects())then A.driver:SetScript('OnUpdate',nil)end
 return true
end
function A.Retry(_,elapsed)
 A.retryElapsed=A.retryElapsed+elapsed;if A.retryElapsed<.25 then return end;A.retryElapsed=0;A.retryAttempts=A.retryAttempts+1
 local attempts=A.retryAttempts
 if attempts>=40 then A.driver:SetScript('OnUpdate',nil);A.Fail('Standalone LoC handover was unavailable. Retry in Alerts.');return end
 A.ApplySettings();if A.waiting then A.retryAttempts=attempts end
end
function A.Preview(value)
 if value==false then
  if not A.previewUntil then return false end
  A.previewUntil=nil
  local controller=A.controller
  if controller then
   -- Static layout samples have no updater for DisableUpdate() to hide.
   -- Clear the sample before the live controller repaints any active effect.
   controller.frame:Hide();controller:DisableUpdate()
   controller.staticLayoutSample=nil
   controller.db=A.cfg.loc;A.previewDB=nil
   controller:SetMoverEnabled(not not A.cfg.loc.frameUnlocked)
  end
  A.CheckLow(true);return false
 end
 if not E.ModuleEnabled('alerts')or InCombatLockdown()then return false end
 if not A.engine or A.failed then local ok=A.ApplySettings();if not ok then return false end end
 A.previewUntil=E.Setup and E.Setup.holdPreview and math.huge or GetTime()+10
 if A.cfg.loc.enabled and not A.cfg.loc.layoutHidden then
  local db={};for k,v in pairs(A.cfg.loc)do db[k]=v end;A.previewDB=db;A.controller.db=db
  local static=E.Setup and E.Setup.layoutOverview
  A.controller.staticLayoutSample=static or nil
  if static then
   A.controller:DisableUpdate()
   db.enableAnimations=false
  end
  A.controller:SetMoverEnabled(true);A.controller.frame:EnableMouse(false)
 end
 if E.Setup and E.Setup.layoutEditing then return true end
 -- Message examples are always local and do not alter episode/rate state.
 if A.cfg.ccEnabled then for _,rule in ipairs(A.rules)do A.Send('LOCAL',A.Format(rule.message,{type=A.StatusNames[rule.kind],remaining=6},rule.timer),true);break end end
 if A.cfg.outgoing.enabled then
  A.OutgoingMessage('LOCAL',false,{type='interrupt',ability='Kick',enemy='Enemy',interrupted='Heal'},true)
  if A.cfg.outgoing.silence then A.OutgoingMessage('LOCAL',true,{type='silence',ability='Silence',enemy='Enemy'},true)end
 end
 A.PreviewCastAnnouncements()
 local low=A.cfg.low
 if low.enabled then
  local effects=E.AlertEffects
  local emote=low.emote~='' and effects.EmoteLabels[low.emote]
  local sound=tonumber(low.sound)or 0
  if emote then A.Send('LOCAL',emote..' emote',true)
  elseif low.channel~=8 then
   A.Send('LOCAL',A.Format(low.message,{type='Low resource',resource='Mana',percent=8,potion=GetItemInfo(13444)or'Major Mana Potion'},false),true)
  elseif sound>0 and effects.SoundLabels[sound]then A.Send('LOCAL',effects.SoundLabels[sound]..' sound',true)end
 end
 A.Wake();return true
end
function A.Unlock(value)
 if InCombatLockdown()then return false end
 if not A.controller then A.ApplySettings()end;if not A.controller then return false end
 A.cfg.loc.frameUnlocked=not not value;A.controller:SetMoverEnabled(not not value)
 return true
end
function A.ResetPositions()
 if InCombatLockdown()then return false end
 local s=A.Settings().loc
 for _,key in ipairs({'framePoint','frameRelative','frameX','frameY','frameScale'})do s[key]=A.seed[key]end
 return A.ApplySettings()
end
function A.ResetVisual()
 local cfg=A.Settings();cfg.loc=A.Copy(A.seed);cfg.locImported=true;return A.ApplySettings()
end
function A.ResetLow()A.Settings().low=A.Copy(A.defaults.low);A.lowState=nil;return A.ApplySettings()end
function A.ResetAnnouncements()A.Settings().announcements=A.Copy(A.defaults.announcements);A.settingsChangeKind='announcements';return A.ApplySettings()end
A.driver:RegisterEvent('PLAYER_LOGIN');A.driver:RegisterEvent('ADDON_LOADED');A.driver:RegisterEvent('PLAYER_ENTERING_WORLD')
A.driver:SetScript('OnEvent',function(_,event,...)
 local unit=...
 if event=='PLAYER_LOGOUT'then A.OnLogout();return end
 if event=='PLAYER_LOGIN'then A.loggedIn=true;A.ApplySettings();return end
 if not A.loggedIn then return end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then A.OnOutgoingLog(...);return end
 if event:find('^UNIT_SPELLCAST_')then A.OnCastAnnouncement(event,...);return end
 if event=='ADDON_LOADED'then if unit=='LossOfControl'then A.ApplySettings()end;return end
 if event=='PLAYER_ENTERING_WORLD'then
  if A.failed or A.waiting then A.ApplySettings()else A.ConfigureOutgoing()end
  A.CheckLow(true);return
 end
 if event=='PLAYER_REGEN_ENABLED'or event=='PLAYER_DEAD'then A.ClearManaPotion()end
 if event:sub(1,5)=='UNIT_'and unit~='player'then return end
 A.CheckLow(false)
end)
-- Preserve native method behavior; unexpected failures release both originals.
for _,name in ipairs({'ApplySettings','Tick','OnEffects','CheckLow','Preview'})do
 local fn=A[name];A[name]=function(...)local ok,a,b=pcall(fn,...);if not ok then return A.Fail(a)end;return a,b end
end
local old=A.OnEffects;A.OnEffects=function(self,event,baseline)return old(self,event,baseline or A.baseline)end
end
