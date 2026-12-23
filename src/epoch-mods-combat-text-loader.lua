-- The host stores the setting and schema. WoW loads the engine only on request.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local id='combatText'
local addon='StormUICombatText'
local L={}
E.CombatTextLoader=L
local function config()return E.Settings(id)end
local nativeCVars={CombatDamage='suppressNativeDamage',CombatHealing='suppressNativeHealing',enableCombatText='replaceNativeIncoming'}
function L.NativeText(cfg,active)
 if not GetCVar or not SetCVar then return end
 local db=EpochModsStormscionDB
 local old=db.combatTextNativeState
 if not old and not active then return end
 old=old or {};db.combatTextNativeState=old
 for name,option in pairs(nativeCVars)do
  local current=GetCVar(name)
  local desired
  local owned=old[name]
  if type(owned)=='string'then owned={original=owned,applied='0'}end
  local suppress=cfg[option]
  if active and current~=nil and (name~='enableCombatText' or suppress)then
   desired=suppress~=false and '0' or '1'
   owned=owned or {original=current}
   owned.applied=desired
   old[name]=owned
  elseif owned then
   if current==owned.applied then desired=owned.original end
   old[name]=nil
  end
  if desired and desired~=current then
   SetCVar(name,desired)
   if name=='enableCombatText'then
    SHOW_COMBAT_TEXT=desired
    if CombatText_UpdateDisplayedMessages then CombatText_UpdateDisplayedMessages()end
   end
  end
 end
 if not next(old)then db.combatTextNativeState=nil end
end
local function legacy(cfg)
 if cfg.legacyMigrated then return end
 cfg.legacyMigrated=true
 local display=E.Settings('displays')
 local old=display and display.combat
 if old and old.enabled==true then
  cfg.enabled=true
  cfg.legacyDisplay=C.Copy(old)
 end
end
function L.ApplySettings()
 local cfg=config()
 if not(E.Profiles and E.Profiles.draft)then legacy(cfg)end
 if cfg.enabled==true and not E.CombatText then
  if InCombatLockdown()then C.RequestApply(id);return false,'Combat Text will load after combat.' end
  local loaded,reason=LoadAddOn(addon)
  if not loaded or not E.CombatText then L.error='Combat Text could not load ('..tostring(reason or 'missing runtime')..').';return false,L.error end
 end
 if E.CombatText then E.CombatText.ApplySettings()
 elseif cfg.enabled~=true then L.NativeText(cfg,false)end
 L.error=nil
 return true
end
local function callRuntime(method,...)
 local ok,message=L.ApplySettings()
 if not ok then return false,message end
 if config().enabled~=true then return false,'Enable Combat Text first.'end
 local action=E.CombatText and E.CombatText[method]
 if not action then return false,'Combat Text controls are unavailable. Check the first Lua error.'end
 return action(...)
end
function L.StopPreview()
 local M=E.CombatText
 if M and M.Preview then M.Preview(false)end
end
function L.Preview(value)
 if value then return callRuntime('Preview',true)end
 L.StopPreview()
 return true
end
function L.IsUnlocked()return E.CombatText and E.CombatText.unlocked or false end
function L.Unlock(value,animate)
 if value==nil then value=not L.IsUnlocked()end
 return callRuntime('SetUnlocked',value,animate)
end
function L.SettingsAction(name)return callRuntime(name)end
local function action(label,name,tooltip,visible)
 return {type='action',label=label,tooltip=tooltip,visible=visible,action=function()return L.SettingsAction(name)end}
end
local function field(key,label,kind,default,options,min,max,step,tooltip)
 return {key=key,label=label,type=kind,default=default,options=options,min=min,max=max,step=step,tooltip=tooltip}
end
local schema={title='Combat Text',description='Scrolling combat events, notifications, and custom triggers. Unlock scroll areas and click an outline to edit it.',hidePreview=true,
 actions={{label='Unlock / lock scroll areas',method='Unlock'}},sections={
 {id='combat_appearance',title='Shared appearance',fields={
   field('font','Font','text','',nil,nil,nil,nil,'Use a LibSharedMedia font name or leave blank for the Storm UI font.'),
   field('normalSize','Normal size','range',17,nil,8,40,1),
   field('criticalSize','Critical size','range',23,nil,8,60,1),
   field('opacity','Opacity (%)','range',100,nil,10,100,1),
   field('outline','Font outline','select',2,{'None','Outline','Thick outline'}),
   field('icons','Spell icons','toggle',true),
   field('iconScale','Icon size (%)','range',100,nil,25,250,5),
   field('sounds','Play event sounds','toggle',true),
 }},
 {id='combat_messages',title='Shared message format',fields={
   field('names','Include unit names','toggle',false),
   field('spellNames','Include spell names with amounts','toggle',false),
   field('schoolColors','Color damage by school','toggle',false),
   field('classColors','Color player names by class','toggle',true),
   field('partialEffects','Show partial effects','toggle',false),
   field('overheal','Show overheal','toggle',false),
   field('overkill','Show overkill','toggle',false),
   field('shortAmounts','Abbreviate amounts','toggle',false),
   action('Colors and message details','EditFormat','Edit school and class colors, and the labels appended to amounts.'),
 }},
 {id='combat_notifications',title='Notifications',fields={
   {key='events.NOTIFICATION_FOCUS_CAST.enabled',label='Interrupt cue for focus',type='toggle',default=false,
    tooltip='Watch hostile focus casts while you have an available interrupt. A question mark means the client cannot confirm range or interruptibility. Configure the sound in Events.'},
   {key='events.NOTIFICATION_ZF_CAST.enabled',label="Zul’Farrak cast warnings",type='toggle',default=false,
    tooltip="Warn when Gahz’rilla starts Freeze Solid. Uses observed casts only. No countdown or party message."},
   {key='events.NOTIFICATION_EXECUTE.enabled',label='Execute below 20% health',type='toggle',getDefault=function()return true end,
    tooltip='Shows Execute! once when the selected enemy falls below 20% health or you select an enemy already in range.'},
   action('Edit power gains','EditPowerGain','Open the Power gain event to choose which ability gains and natural ticks to show.'),
   {key='events.NOTIFICATION_CASTS_REMAINING.enabled',label='Casts remaining alert',type='toggle',default=false},
   action('Edit cast alerts','EditCastBudgets','Add spells and choose a threshold and sound for each alert.'),
   {type='action',label='Use Last powershift preset',visible=function()
    if not (E.CastBudgetEntries and UnitClass and select(2,UnitClass('player'))=='DRUID')then return false end
    for _,entry in pairs(E.CastBudgetEntries(config()))do if tonumber(entry.spell)==768 then return false end end
    return true
   end,action=function()
    if E.SeedDruidCastBudget({combatText=config()})then C.RequestApply(id)end
   end},
 }},
 {id='combat_filters',title='Filters and merging',fields={
   field('minDamage','Minimum damage','range',0,nil,0,100000,1),
   field('minHealing','Minimum healing','range',0,nil,0,100000,1),
   field('minPower','Minimum power change','range',0,nil,0,10000,1),
   field('ignoreFullOverheal','Hide fully overhealed HoTs','toggle',true),
   field('merge','Merge matching combat events','toggle',true),
   field('mergeWindow','Merge window (ms)','range',200,nil,0,1000,10),
   field('showMergeCount','Show merged normal and critical hit counts','toggle',false),
   field('dotThrottle','Damage-over-time window (ms)','range',200,nil,0,10000,50),
   field('hotThrottle','Healing-over-time window (ms)','range',300,nil,0,10000,50),
   field('powerThrottle','Power gain window (ms)','range',300,nil,0,10000,50),
   field('minimumCooldown','Minimum Ready cooldown (sec)','range',5,nil,2,300,1),
   {key='readyOnly',type='text',label='Only these Ready spells',default='',findSpell='append',
    tooltip='Leave blank to watch all qualifying cooldowns, or choose specific spells.'},
   action('Spell filters','EditFilters','Set per-spell suppression, merge exceptions, throttles, name substitutions, and Ready exclusions.'),
   action('Custom triggers','EditTriggers','Choose events, conditions, exceptions, and the destination scroll area.'),
 }},
 {id='combat_ownership',title='On-screen text ownership',fields={
   field('replaceNativeIncoming','Replace Blizzard incoming text','toggle',true,nil,nil,nil,nil,'Replaces Blizzard incoming and notification text while Combat Text is running.'),
   field('suppressNativeDamage','Suppress Blizzard damage','toggle',true,nil,nil,nil,nil,'Hide Blizzard outgoing damage numbers while Combat Text is enabled. Turn this off to show them.'),
   field('suppressNativeHealing','Suppress Blizzard healing','toggle',true,nil,nil,nil,nil,'Hide Blizzard outgoing healing numbers while Combat Text is enabled. Storm UI healing uses its own event settings.'),
 }},
}}
local defaults={enabled=false}
for _,section in ipairs(schema.sections)do
 for _,f in ipairs(section.fields)do if f.key then defaults[f.key]=f.default end end
end
if E.Profiles then E.Profiles.RegisterDefaults(id,defaults)end
C.RegisterModule(id,L,schema)
local login=CreateFrame('Frame')
login:RegisterEvent('PLAYER_LOGIN')
login:SetScript('OnEvent',function(self)
 self:UnregisterEvent('PLAYER_LOGIN')
 local ok,message=L.ApplySettings()
 if not ok and message then E.Print(message)end
end)
end
