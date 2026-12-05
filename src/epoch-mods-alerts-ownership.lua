-- Runtime-only handover: the original LoC saved profile stays serializable.
do
local E=EpochModsStormscion;local A=E.Alerts
local native
local function eachFrame(callback)
 if EnumerateFrames then local f=EnumerateFrames();while f do callback(f);f=EnumerateFrames(f)end
 elseif UIParent and UIParent.GetChildren then for _,f in ipairs({UIParent:GetChildren()})do callback(f)end end
end
function A.AcquireNative()
 if native then return true end
 if not LoCDB or not LoCDB.profile then return true end
 local profile=LoCDB.profile;local controller,tracker
 eachFrame(function(f)
  local owner=f._owner
  if type(owner)=='table'and owner.db==profile and owner.PlayerAuraUpdate and owner.ProcessCombatLogEvent then tracker=owner end
  if f.AbilityName and f.TimeLeft and f.RedLineBottom and f.RedLineBottom.Anim then
   local c=f.RedLineBottom.Anim._owner or owner
   if type(c)=='table'and c.db==profile and c.UpdateDisplay then controller=c end
  end
 end)
 if not tracker or not controller then return false,'Waiting for standalone LoC initialization'end
 native={profile=profile,enabled=profile.enabled,controller=controller,tracker=tracker,serialized=A.Copy(profile)}
 LoCDB.profile=native.serialized;profile.enabled=false
 tracker.frame:UnregisterAllEvents();controller:DisableUpdate();controller.frame:Hide()
 EpochModsStormscionDB.alertsLoCRecoveryV4=EpochModsStormscionDB.alertsLoCRecoveryV4 or A.Copy(native.serialized)
 A.native=native;return true
end
function A.ReleaseNative()
 if not native then return end
 local n=native;native=nil;A.native=nil
 n.profile.enabled=n.enabled;LoCDB.profile=n.profile
 local t=n.tracker
 for _,event in ipairs({'UNIT_AURA','COMBAT_LOG_EVENT_UNFILTERED','PLAYER_ENTERING_WORLD'})do t.frame:RegisterEvent(event)end
 if n.profile.enabled then t:PlayerAuraUpdate();n.controller:UpdateDisplay(false)end
end
function A.OwnsControlAnnouncements()return A.cfg and E.ModuleEnabled('alerts')and not A.failed end
function A.ReplacesLegacyInterrupt(...)
 if select(2,...)~='SPELL_INTERRUPT'or not A.OwnsControlAnnouncements()or not A.engine then return false end
 local dest=A.engine.Compat:ParseSpellInterrupt(...)
 return dest==UnitGUID('player')
end
function A.ReconcileLegacyInterrupt(force)
 local wanted=A.OwnsControlAnnouncements()
 if not wanted then A.RestoreLegacyInterrupt();return end
 if force or A.legacyDirty or not A.legacyChecked then
  A.legacyDirty=nil;A.legacyChecked=true
  eachFrame(function(f)
   if f.interruptEventsAvailable==true and f.GetScript and f.IsEventRegistered and f:IsEventRegistered('UNIT_SPELLCAST_SENT')and f:IsEventRegistered('COMBAT_LOG_EVENT_UNFILTERED')then
    local old=f:GetScript('OnEvent');local record=A.legacyFrames[f]
    if old and(not record or old~=record.wrapper)then
     local wrapped=function(self,event,...)
      if event=='COMBAT_LOG_EVENT_UNFILTERED'and A.ReplacesLegacyInterrupt(...)or A.ReplacesLegacyCast(event,...)then return end
      return old(self,event,...)
     end
     A.legacyFrames[f]={original=old,wrapper=wrapped};f:SetScript('OnEvent',wrapped)
    end
   end
  end)
 end
end
function A.RestoreLegacyInterrupt()
 for f,r in pairs(A.legacyFrames)do if f:GetScript('OnEvent')==r.wrapper then f:SetScript('OnEvent',r.original)end;A.legacyFrames[f]=nil end
 A.legacyChecked=nil
end
A.driver:RegisterEvent('PLAYER_LOGOUT')
-- Restore the source object's enabled value before normal SavedVariables flush.
A.OnLogout=A.ReleaseNative
end
