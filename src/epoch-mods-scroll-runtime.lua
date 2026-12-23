-- Live ownership, readiness and non-combat-log notifications.
do
local E=EpochModsStormscion
local M=E.CombatText
local targetHealth=E.CPA.TargetHealth
local executeID='NOTIFICATION_EXECUTE'
local budgetID=M.castBudgetID
local driver=CreateFrame('Frame')
M.driver=driver
local config
local watched,registered,cooldowns,pending,only={},{},{},{},{}
local due,nextReadyScan,lastCP
local renderWork
local tick
local budgets,budgetProfile={},nil
local budgetPowerEvents={[0]='UNIT_MANA',[1]='UNIT_RAGE',[2]='UNIT_FOCUS',[3]='UNIT_ENERGY',[6]='UNIT_RUNIC_POWER'}
local naturalPowerOptions={[0]='powerManaNatural',[1]='powerRageNatural',[3]='powerEnergyNatural'}
local naturalPowerByEvent={UNIT_MANA=0,UNIT_RAGE=1,UNIT_ENERGY=3}
local powerResetEvents={PLAYER_ENTERING_WORLD=true,PLAYER_DEAD=true,PLAYER_ALIVE=true,PLAYER_UNGHOST=true}
local powerSamples={}
local activePower,powerWork
local powerMatchWindow=.18
local catEnergy
local catEnergyLogWindow=.4
local catFormID,furorID=768,17099
local catTalentEvents={PLAYER_TALENT_UPDATE=true,ACTIVE_TALENT_GROUP_CHANGED=true,PLAYER_ENTERING_WORLD=true}
local function learnedFuror()
 local name=GetSpellInfo and GetSpellInfo(17056)
 if name and GetNumTalentTabs and GetNumTalents and GetTalentInfo then
  local group=GetActiveTalentGroup and GetActiveTalentGroup()
  for tab=1,GetNumTalentTabs()or 0 do
   for index=1,GetNumTalents(tab)or 0 do
    local talent,_,_,_,rank=GetTalentInfo(tab,index,false,false,group)
    if talent==name then return (rank or 0)>0 end
   end
  end
 end
 if IsSpellKnown then
  for _,id in ipairs({17056,17058,17059,17060,17061})do
   local known=IsSpellKnown(id)
   if known==true or known==1 then return true end
  end
 end
 return false
end
local budgetCostEvents={PLAYER_ENTERING_WORLD=true,SPELLS_CHANGED=true,PLAYER_TALENT_UPDATE=true,
 ACTIVE_TALENT_GROUP_CHANGED=true,PLAYER_LEVEL_UP=true,UNIT_AURA=true,UNIT_MAXMANA=true}
local function refreshBudgetCost(budget)
 local cost,power,name,icon=E.SpellRules.ResourceCost(budget.spell)
 budget.cost=budget.override>0 and budget.override or cost
 budget.power=power or (budget.override>0 and 0 or nil)
 budget.name,budget.icon=name,icon
 if budget.catOnly then budget.catName=GetSpellInfo and GetSpellInfo(768)end
end
local function checkBudget(budget,announce)
 local inCombat=UnitAffectingCombat and UnitAffectingCombat('player')
 if (budget.combatOnly and not inCombat)or (UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then
  budget.warned=nil
  return
 end
 if not (budget.name and budget.cost and budget.cost>0 and budgetPowerEvents[budget.power] and UnitPower)then return end
 local power=UnitPower('player',budget.power)
 if type(power)~='number'then return end
 local count=math.floor(power/budget.cost)
 if count>budget.threshold then budget.warned=nil end
 if not announce or count~=budget.threshold or budget.warned then return end
 if budget.catOnly then
  local form=GetShapeshiftForm and GetShapeshiftForm()
  if not (form and form>0 and budget.catName and GetShapeshiftFormInfo
      and select(2,GetShapeshiftFormInfo(form))==budget.catName)then return end
 end
 budget.warned=true
 M.Notify(budgetID,count,budget.name,budget.icon,nil,nil,budget.settings)
end
local function configureBudget(cfg)
 local nextBudgets={}
 if M.active and M.EventIsEnabled(budgetID)then
  for key,settings in pairs(cfg.castBudgets)do
   local spell=tonumber(settings.spell)
   if spell and spell>0 and not settings.disabled then
    local threshold=math.max(1,math.min(10,math.floor(tonumber(settings.threshold)or 1)))
    local override=tonumber(settings.cost)or 0
    local combatOnly=settings.combatOnly~=false
    local catOnly=settings.catOnly==true
    local budget=budgetProfile==cfg and budgets[key]
    if not budget or budget.settings~=settings or budget.spell~=spell or budget.threshold~=threshold
        or budget.override~=override or budget.combatOnly~=combatOnly or budget.catOnly~=catOnly then
     budget={settings=settings,spell=spell,threshold=threshold,override=override,combatOnly=combatOnly,catOnly=catOnly}
    end
    refreshBudgetCost(budget)
    nextBudgets[key]=budget
   end
  end
 end
 budgets,budgetProfile=nextBudgets,cfg
end
local function handleBudgetEvent(event,unit)
 if (event=='UNIT_AURA'or event=='UNIT_MAXMANA')and unit~='player'then return end
 if budgetCostEvents[event]then
  for _,budget in pairs(budgets)do
   refreshBudgetCost(budget)
   checkBudget(budget,event~='PLAYER_ENTERING_WORLD')
  end
 else
  local shared=event=='PLAYER_REGEN_DISABLED'or event=='PLAYER_REGEN_ENABLED'or event=='UPDATE_SHAPESHIFT_FORM'
    or event=='PLAYER_DEAD'or event=='PLAYER_ALIVE'or event=='PLAYER_UNGHOST'
  for _,budget in pairs(budgets)do
   if shared or (unit=='player'and event==budgetPowerEvents[budget.power])then checkBudget(budget,true)end
  end
 end
end
local function wakeDriver()
 if not driver:GetScript('OnUpdate')then driver:SetScript('OnUpdate',tick)end
end
local function resetCatEnergy()
 local inCat=UnitPowerType('player')==3
 catEnergy={inCat=inCat,value=inCat and UnitPower('player',3)or 0,
  catName=GetSpellInfo and GetSpellInfo(catFormID),furor=learnedFuror()}
end
local function observeCatEnergy(event,unit,spell,spellID)
 if not catEnergy then return end
 if catTalentEvents[event]or powerResetEvents[event]then resetCatEnergy();return end
 if not catEnergy.furor then return end
 local cast=event=='UNIT_SPELLCAST_SUCCEEDED'and unit=='player'
  and (tonumber(spellID)==catFormID or spell and spell==catEnergy.catName)
 if not cast and event~='UPDATE_SHAPESHIFT_FORM'
    and (unit~='player'or (event~='UNIT_DISPLAYPOWER'and event~='UNIT_ENERGY'))then return end
 local state=catEnergy
 local inCat=UnitPowerType('player')==3
 local value=inCat and UnitPower('player',3)or 0
 local now=GetTime()
 local entered=inCat and not state.inCat
 if entered then
  state.enteredAt=now
  state.base=0
 elseif state.inCat and not inCat then
  state.due,state.amount=nil,nil
 end
 local sameEntry=state.enteredAt and now-state.enteredAt<catEnergyLogWindow
 if not state.due and (entered or cast and not sameEntry)then
  state.base=entered and 0 or state.value
  state.due,state.amount,state.otherGain=now+powerMatchWindow,nil,0
  wakeDriver()
 end
 state.inCat,state.value=inCat,value
 if not inCat or not state.due or state.amount or (cast and not entered)then return end
 local gain=value-state.base
 if gain>0 then state.amount=gain;return gain end
end
local function settleCatEnergy(now)
 local state=catEnergy
 if not state or not state.due or now<state.due then return end
 local logged=state.loggedAt and state.loggedAt>=state.due-powerMatchWindow-catEnergyLogWindow
 state.due=nil
 local amount=(state.amount or 0)-state.otherGain
 if not logged and amount>0 and state.inCat and M.ShowCatEnergyGain(amount)then
  state.reportedUntil=now+catEnergyLogWindow
 end
end
local function resetPowerSample(state,power)
 state.value=UnitPower('player',power)
 state.maximum=UnitPowerMax and UnitPowerMax('player',power)
 state.gain,state.due,state.credit,state.creditUntil=nil,nil,nil,nil
end
local function resetPowerSamples()
 activePower=UnitPowerType('player')
 for power,state in pairs(powerSamples)do resetPowerSample(state,power)end
 powerWork=nil
end
local function flushPowerSample(state,power,now)
 if state.due and now>=state.due then
  if state.gain>0 then M.ShowNaturalPowerGain(power,state.gain)end
  state.gain,state.due=nil,nil
 end
 return state.due~=nil
end
-- An energize log and its UNIT_* update can arrive in either order.
-- Only the unmatched portion of a power increase is treated as regeneration.
function M.RecordPowerAbility(power,gain,spellID)
 local now
 if power==3 and catEnergy then
  now=GetTime()
  if spellID==furorID then
   catEnergy.loggedAt=now
   if catEnergy.reportedUntil and now<=catEnergy.reportedUntil then
    catEnergy.reportedUntil=nil
    return true
   end
   if catEnergy.due and catEnergy.amount then return end
  elseif catEnergy.due then catEnergy.otherGain=catEnergy.otherGain+gain end
 end
 local state=powerSamples[power]
 if not state then return end
 now=now or GetTime()
 flushPowerSample(state,power,now)
 if state.gain then
  local matched=math.min(state.gain,gain)
  state.gain,gain=state.gain-matched,gain-matched
  if state.gain==0 then state.gain,state.due=nil,nil end
 end
 if gain>0 then
  local credit=state.creditUntil and now<state.creditUntil and state.credit or 0
  state.credit,state.creditUntil=credit+gain,now+powerMatchWindow
 end
end
local function observePower(event,unit,catGain)
 if not next(powerSamples)then return end
 if powerResetEvents[event]then resetPowerSamples();return end
 local power=naturalPowerByEvent[event]
 if unit~='player'or (event~='UNIT_DISPLAYPOWER'and power==nil)then return end
 local current=UnitPowerType('player')
 if current~=activePower then
  activePower=current
  for id,state in pairs(powerSamples)do if id~=0 then resetPowerSample(state,id)end end
 end
 local state=powerSamples[power]
 if not state or (power~=0 and power~=current)or (UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then return end
 local value,maximum=UnitPower('player',power),UnitPowerMax and UnitPowerMax('player',power)
 if maximum~=state.maximum then resetPowerSample(state,power);return end
 local delta=(value or 0)-(state.value or value or 0)
 state.value=value
 if delta<=0 then return end
 local now=GetTime()
 flushPowerSample(state,power,now)
 local matched=0
 if state.creditUntil and now<state.creditUntil then
  matched=math.min(delta,state.credit)
  delta,state.credit=delta-matched,state.credit-matched
 end
 if state.credit==0 or value==maximum then state.credit,state.creditUntil=nil,nil end
 if power==3 and catGain then delta=delta-math.max(0,catGain-matched)end
 if delta<=0 then return end
 state.gain=(state.gain or 0)+delta
 state.due=state.due or now+powerMatchWindow
 powerWork=true
 wakeDriver()
end
local function readyEnabled()
 return M.EventIsEnabled('NOTIFICATION_COOLDOWN')or M.HasTrigger('SKILL_COOLDOWN')
end
local function executeNotice(guid,announce)
 if guid and announce then M.Notify(executeID)end
end
local function triggerReady(name,id)
 if M.HasTrigger('SKILL_COOLDOWN')then
  M.CheckTriggers('SKILL_COOLDOWN',{skillName=name,skillID=id,sourceUnit='player',recipientUnit='player'})
 end
 M.Notify('NOTIFICATION_COOLDOWN',nil,name,M.SpellIcon(id,name))
end
local function schedule(when)
 -- Use the shared driver for deadlines. Stopping an animation group here can crash the 3.3.5 client.
 due=when
 if when then wakeDriver()end
end
function M.ScanCooldowns(newCasts)
 if not GetSpellCooldown or not readyEnabled()or not(next(cooldowns)or newCasts and next(pending))then return end
 local now=GetTime()
 if newCasts then
  for name,id in pairs(pending)do
   local start,duration,ready=GetSpellCooldown(name)
   local rule=M.RuleFor(config.spells,id,name)
   if (next(only)==nil or only[id]or only[name])and not(rule and rule.skipReady)then
    if start and duration and ready~=0 and duration>=config.minimumCooldown then
     local t=cooldowns[name]or{};cooldowns[name]=t
     t.id,t.ends=id,start+duration;pending[name]=nil
    elseif now>=nextReadyScan then pending[name]=nil end
   else pending[name]=nil end
  end
 end
 local nextEnd
 for name,t in pairs(cooldowns)do
  local start,duration,ready=GetSpellCooldown(name)
  if start and duration and duration>=config.minimumCooldown then t.ends=start+duration end
  if not start or ready==0 then cooldowns[name]=nil
  elseif now+.02>=t.ends or duration and duration<=1.5 then
   triggerReady(name,t.id~=0 and t.id or nil)
   cooldowns[name]=nil
  elseif not nextEnd or t.ends<nextEnd then nextEnd=t.ends end
 end
 schedule(nextEnd)
end
local chatFormats={
 CHAT_MSG_COMBAT_HONOR_GAIN={{'COMBATLOG_HONORGAIN','NOTIFICATION_HONOR_GAIN'},{'COMBATLOG_HONORAWARD','NOTIFICATION_HONOR_GAIN'}},
 CHAT_MSG_COMBAT_FACTION_CHANGE={{'FACTION_STANDING_INCREASED','NOTIFICATION_REP_GAIN'},{'FACTION_STANDING_DECREASED','NOTIFICATION_REP_LOSS'}},
 CHAT_MSG_COMBAT_XP_GAIN={{'COMBATLOG_XPGAIN_FIRSTPERSON','NOTIFICATION_EXPERIENCE_GAIN'},{'COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED','NOTIFICATION_EXPERIENCE_GAIN'}},
 CHAT_MSG_SKILL={{'SKILL_RANK_UP','NOTIFICATION_SKILL_GAIN'},{'ERR_SKILL_UP_SI','NOTIFICATION_SKILL_GAIN'}},
}
local function compile(format)
 if type(format)~='string'then return end
 local value=format:gsub('([%(%)%.%+%-%[%]%^%$%?%*])','%%%1')
 value=value:gsub('%%%%','\1'):gsub('%%%d+%%%$([ds])','%%%1')
 value=value:gsub('%%([ds])',function(code)return code=='d'and'(%d+)'or'(.+)'end):gsub('\1','%%%%')
 return '^'..value
end
local function syncEvents(enabled,triggerEvents)
 wipe(watched)
 wipe(powerSamples)
 if M.ConfigureCues then M.ConfigureCues(enabled,watched)end
 powerWork=nil
 catEnergy=nil
 if enabled then
  watched.COMBAT_LOG_EVENT_UNFILTERED=true;watched.UNIT_PET=true;watched.PLAYER_ENTERING_WORLD=true
  watched.PLAYER_REGEN_DISABLED=true;watched.PLAYER_REGEN_ENABLED=true
  for event,items in pairs(chatFormats)do
   for _,entry in ipairs(items)do
    if M.EventIsEnabled(entry[2]) or M.HasTrigger(event)then watched[event]=true;entry.pattern=compile(_G[entry[1]])end
   end
  end
  if GetSpellCooldown and readyEnabled()then
   watched.UNIT_SPELLCAST_SUCCEEDED=true;watched.SPELL_UPDATE_COOLDOWN=true
  end
  if M.EventIsEnabled('NOTIFICATION_COMBO_POINTS')or M.EventIsEnabled('NOTIFICATION_COMBO_POINTS_FULL')then
   watched.UNIT_COMBO_POINTS=true;watched.PLAYER_TARGET_CHANGED=true
  end
  if M.EventIsEnabled('NOTIFICATION_MONSTER_EMOTE')then watched.CHAT_MSG_MONSTER_EMOTE=true;watched.CHAT_MSG_RAID_BOSS_EMOTE=true end
  if UnitPower and UnitPowerType and M.EventIsEnabled('NOTIFICATION_POWER_GAIN')then
   if config.powerEnergyAbilities and UnitClass and select(2,UnitClass('player'))=='DRUID'then
    resetCatEnergy()
    watched.UNIT_DISPLAYPOWER=true;watched.UNIT_ENERGY=true
    watched.UPDATE_SHAPESHIFT_FORM=true;watched.UNIT_SPELLCAST_SUCCEEDED=true
    for event in pairs(catTalentEvents)do watched[event]=true end
    for event in pairs(powerResetEvents)do watched[event]=true end
   end
   for power,key in pairs(naturalPowerOptions)do
    if config[key]then
     powerSamples[power]={}
     watched[budgetPowerEvents[power]]=true
    end
   end
   if next(powerSamples)then
    resetPowerSamples()
    watched.UNIT_DISPLAYPOWER=true
    for event in pairs(powerResetEvents)do watched[event]=true end
   end
  end
  if next(budgets)then
   for event in pairs(budgetCostEvents)do watched[event]=true end
   for _,event in pairs(budgetPowerEvents)do watched[event]=true end
   watched.UPDATE_SHAPESHIFT_FORM=true
   watched.PLAYER_DEAD=true;watched.PLAYER_ALIVE=true;watched.PLAYER_UNGHOST=true
  end
  for event in pairs(triggerEvents or {})do watched[event]=true end
 end
 if not watched.UNIT_COMBO_POINTS then lastCP=nil end
 for event in pairs(registered)do
  if not watched[event]then driver:UnregisterEvent(event);registered[event]=nil end
 end
 for event in pairs(watched)do
  if not registered[event]then driver:RegisterEvent(event);registered[event]=true end
 end
end
local function showNotice(event,message)
 if type(message)~='string'then return end
 for _,entry in ipairs(chatFormats[event])do
  if entry.pattern then
   local a,b=message:match(entry.pattern)
   if a then
    local name,n
    if tonumber(a)then n=tonumber(a);name=b else name=a;n=tonumber(b)end
    if n then
     if event~='CHAT_MSG_SKILL'or not(E.TextDisplays and E.TextDisplays.SkillNoticeOwnsOutput and E.TextDisplays.SkillNoticeOwnsOutput())then
      M.Notify(entry[2],n,name,M.SpellIcon(nil,name))
     end
     return
    end
   end
  end
 end
end
function M.SkillNoticeOwnsOutput()
 return M.active and M.EventIsEnabled('NOTIFICATION_SKILL_GAIN')
end
function M.ShowSkillNotice(name,rank,icon)
 if not M.SkillNoticeOwnsOutput()then return false end
 return M.Notify('NOTIFICATION_SKILL_GAIN',tonumber(rank),name,icon)
end
local function migrateCompact(cfg)
 local legacy=cfg.legacyDisplay
 if not legacy then return end
 cfg.legacyDisplay=nil
 for _,name in ipairs({'incoming','outgoing','ready'})do
  local a=M.Area(cfg,name)
  a.x,a.y,a.scale=legacy[name..'X'] or a.x,legacy[name..'Y'] or a.y,legacy.scale or a.scale
  a.disabled=name~='ready'and legacy[name]==false or name=='ready'and not legacy.ready
 end
 cfg.overheal,cfg.overkill=not not legacy.extras,not not legacy.extras
 for _,event in ipairs(M.catalog)do
  if event.area=='incoming'and legacy.icons==false then cfg.events[event.id]={hideIcon=true}end
  if event.kind=='outcome'and legacy.outcomes==false then
   local out=cfg.events[event.id]or{};out.enabled=false;cfg.events[event.id]=out
  end
 end
 cfg.events.NOTIFICATION_COOLDOWN={enabled=legacy.ready==true}
 cfg.readyOnly=legacy.readySpells or ''
end
local function apply()
 local cfg=M.Config()
 if config~=cfg then M.ClearRows();M.ClearBatches();wipe(cooldowns);wipe(pending);schedule(nil)end
 migrateCompact(cfg)
 config=cfg;M.settings=cfg
 M.UpdateAreas(cfg)
 M.RebuildEvents(cfg)
 local triggerEvents=M.CompileTriggers(cfg)
 wipe(only)
 for token in (cfg.readyOnly or''):gmatch('%d+')do
  local id=tonumber(token);local name=GetSpellInfo and GetSpellInfo(id)
  only[id]=true;if name then only[name]=true end
 end
 local drafting=E.Profiles and E.Profiles.draft
 M.active=cfg.enabled==true and not drafting
 E.CombatTextLoader.NativeText(config,M.active and not drafting)

 configureBudget(cfg)
 syncEvents(M.active,triggerEvents)
 if targetHealth then targetHealth.Listen('combatText',M.active and M.EventIsEnabled(executeID)and executeNotice or nil)end
 if not(M.active and GetSpellCooldown and readyEnabled())then
  wipe(cooldowns);wipe(pending);nextReadyScan=nil;schedule(nil)
 end
 if not cfg.enabled then
  M.preview=false
  if M.SetUnlocked then M.SetUnlocked(false)end
  M.ClearRows()
  renderWork=false
  driver:SetScript('OnUpdate',nil)
 elseif M.SyncEditor then M.SyncEditor()end
 return true
end
M.ApplySettings=apply
function M.RebindProfile()config=nil end
function M.Wake()
 renderWork=true
 wakeDriver()
end
tick=function()
 local now=GetTime()
 if M.FocusCheckAt and now>=M.FocusCheckAt then M.CheckFocusCast()end
 if next(pending)and nextReadyScan and now>=nextReadyScan then M.ScanCooldowns(true)end
 if due and now>=due then M.ScanCooldowns(false)end
 settleCatEnergy(now)
 if powerWork then
  powerWork=nil
  for power,state in pairs(powerSamples)do
   if flushPowerSample(state,power,now)then powerWork=true end
  end
 end
 if renderWork then
  renderWork=false
  local batches=M.FlushBatches(now)
  local preview=M.PulsePreview and M.PulsePreview(now)
  local rows=M.DrawPending(now)
  renderWork=renderWork or batches or rows or preview
 end
 if not(renderWork or powerWork or due or M.FocusCheckAt or (catEnergy and catEnergy.due)or next(pending))then driver:SetScript('OnUpdate',nil)end
end
local function updateComboPoints(notify)
 if not GetComboPoints then return end
 local count=GetComboPoints('player','target')or 0
 local gained=count>(lastCP or 0)
 lastCP=count
 if notify and gained then
  local full='NOTIFICATION_COMBO_POINTS_FULL'
  local event=count>=5 and M.EventIsEnabled(full)and full or'NOTIFICATION_COMBO_POINTS'
  M.Notify(event,count)
 end
end
driver:SetScript('OnEvent',function(_,event,...)
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then
  if select('#',...)==0 and CombatLogGetCurrentEventInfo then M.OnCombatLog(CombatLogGetCurrentEventInfo())else M.OnCombatLog(...)end
  return
 end
 local unit,spell,_,_,spellID=...
 if M.CueEvent then M.CueEvent(event,unit)end
 if next(budgets)then handleBudgetEvent(event,unit)end
 local catGain=observeCatEnergy(event,unit,spell,spellID)
 if catGain then observePower('UNIT_ENERGY','player',catGain)
 elseif event=='UNIT_DISPLAYPOWER'or naturalPowerByEvent[event]or powerResetEvents[event]then observePower(event,unit)
 elseif catEnergy and event=='UPDATE_SHAPESHIFT_FORM'then observePower('UNIT_DISPLAYPOWER','player')end
 if event=='UNIT_PET'or event=='PLAYER_ENTERING_WORLD'then
  M.RefreshUnits()
  if event=='PLAYER_ENTERING_WORLD'and watched.UNIT_COMBO_POINTS then updateComboPoints(false)end
 elseif event=='PLAYER_TARGET_CHANGED'then
  updateComboPoints(false)
 elseif event=='PLAYER_REGEN_DISABLED'then
  if M.SetUnlocked then M.SetUnlocked(false)end
  M.Preview(false);M.Notify('NOTIFICATION_COMBAT_ENTER')
 elseif event=='PLAYER_REGEN_ENABLED'then M.Notify('NOTIFICATION_COMBAT_LEAVE')
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'and watched.SPELL_UPDATE_COOLDOWN and unit=='player'and type(spell)=='string'then
  pending[spell]=tonumber(spellID)or 0
  nextReadyScan=GetTime()+.22;wakeDriver()
 elseif event=='SPELL_UPDATE_COOLDOWN'then M.ScanCooldowns(true)
 elseif event=='UNIT_COMBO_POINTS'and unit=='player'then
  updateComboPoints(true)
 elseif event=='CHAT_MSG_MONSTER_EMOTE'or event=='CHAT_MSG_RAID_BOSS_EMOTE'then M.Notify('NOTIFICATION_MONSTER_EMOTE',nil,unit,nil,spell)
 elseif chatFormats[event]then showNotice(event,unit)
 elseif event:find('^UNIT_')then
  M.UnitTrigger(event,unit)
 end
end)
end
