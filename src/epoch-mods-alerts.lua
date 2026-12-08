-- Storm UI Alerts: control effects and explicit, bounded announcement rules.
do
local E=EpochModsStormscion
local effects=E.AlertEffects
local A={effects={},rules={},legacyFrames={},loggedIn=false};E.Alerts=A
local minimumInterval,nextSendAt=5,-math.huge
local function copy(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=copy(x)end;return t end
A.Copy=copy
A.seed={
 enabled=true,framePoint='CENTER',frameRelative='CENTER',frameX=0,frameY=-90,frameScale=.75,
 frameUnlocked=false,showBackground=false,showRedLines=false,timerDecimal=false,dynamicTextOn=true,
 enablePulse=true,enableAnimations=true,showStatusText=true,soundEnabled=false,logUnknown=false,
 customAuras={},customInterrupts={},priorityByKind={},displayTypeByKind={},
}
A.Kinds={'SCHOOL_INTERRUPT','STUN','SILENCE','INCAP','FEAR','HORROR','CYCLONE','BANISH','POLYMORPH','SAP','CHARM','DISORIENT','FREEZE','SHACKLE','SLEEP','ROOT','DISARM'}
A.StatusNames={SCHOOL_INTERRUPT='interrupted',STUN='stunned',SILENCE='silenced',INCAP='incapacitated',FEAR='feared',HORROR='horrified',CYCLONE='cycloned',BANISH='banished',POLYMORPH='polymorphed',SAP='sapped',CHARM='charmed',DISORIENT='disoriented',FREEZE='frozen',SHACKLE='shackled',SLEEP='asleep',ROOT='rooted',DISARM='disarmed'}
local defaults={enabled=true,ccEnabled=false,announcements={types={},channel=4,message='I am {type}{timer}',timer=true},
 routing={partyOnly=true,allowRaid=false},
 outgoing={enabled=false,icon=true,channel=4,message='Interrupted {enemy}: {interrupted} ({ability})',silence=false,
  silenceMessage='Silenced {enemy} ({ability})'},
 casts={resurrections=false,utility=false,channel=4,presets={},spellIds='',
  resurrectionMessage='Resurrecting {target} ({spell})',utilityMessage='Cast {spell}{onTarget}'},
 low={enabled=true,resource=1,manaThreshold=5,threshold=10,channel=2,message='OOM pot CD',sound=0,emote='',combatOnly=true,cooldown=60,requirePotion=true,
 potionIds='13444, 13443, 6149, 3827, 3385, 2455, 18841'}}
A.defaults=defaults
local function merge(t,s)for k,v in pairs(s)do if t[k]==nil then t[k]=copy(v)elseif type(v)=='table'and type(t[k])=='table'and k~='ccRules'then merge(t[k],v)end end end
local function oldKind(rule,loc)
 if rule.kind and rule.kind~='ANY'then return rule.kind end
 local spell=tostring(rule.spell or''):match('^%s*(.-)%s*$');if spell==''then return'ANY'end
 if not A.engine then A.engine=A.CreateEngine()end
 local id=tonumber(spell);local data=A.engine.Data
 if id then return loc.customAuras[id]or data.AURA_CC[id]or((loc.customInterrupts[id]or data.INTERRUPT_LOCKOUT[id])and'SCHOOL_INTERRUPT')end
 for _,map in ipairs({loc.customAuras,data.AURA_CC})do for number,kind in pairs(map)do if GetSpellInfo(number)==spell then return kind end end end
 for _,map in ipairs({loc.customInterrupts,data.INTERRUPT_LOCKOUT})do for number in pairs(map)do if GetSpellInfo(number)==spell then return'SCHOOL_INTERRUPT'end end end
end
function A.Settings()
 local s=E.Settings('alerts')
 if not s.routing and s.low then
  s.routing={partyOnly=s.low.groupOnly~=false,allowRaid=s.low.allowRaid==true}
 end
 merge(s,defaults)
 if not s.locImported then s.loc=copy(LoCDB and LoCDB.profile or A.seed);s.locImported=true end
 merge(s.loc,A.seed)
 if not s.announcementTypesV1 then
  local rules=s.ccRules or{};local first
  if #rules>0 then s.legacyAnnouncementRulesV4={enabled=not not s.ccEnabled,rules=copy(rules)}end
  for _,rule in ipairs(rules)do if rule.enabled~=false then
   first=first or rule
   local previousKind=s.ccEnabled and oldKind(rule,s.loc)
   if previousKind then for _,kind in ipairs(A.Kinds)do
    if(previousKind=='ANY'or previousKind==kind)and s.announcements.types[kind]==nil then s.announcements.types[kind]=true end
   end end
   -- Preserve custom LoC recognition already configured through the old editor.
   local id=tonumber(rule.spell)
   if rule.recognize and id and rule.kind then
    if rule.kind=='SCHOOL_INTERRUPT'and(rule.lockout or 0)>0 then s.loc.customInterrupts[id]=rule.lockout
    elseif A.StatusNames[rule.kind]then s.loc.customAuras[id]=rule.kind end
   end
  end end
  if first then
   s.announcements.channel=first.channel or s.announcements.channel
   if first.timer~=nil then s.announcements.timer=first.timer end
  end
  s.ccRules=nil;s.nextRuleID=nil;s.announcementTypesV1=true
 end
 return s
end
if E.Profiles then local d=copy(defaults);d.loc=copy(A.seed);d.locImported=true;E.Profiles.RegisterDefaults('alerts',d)end
E.CPA.modules.alerts=A
A.ChannelLabels={'Local','Party','Raid','Group','Say','Yell','Emote'}
local channels={[2]='PARTY',[3]='RAID',[5]='SAY',[6]='YELL',[7]='EMOTE'}
function A.Channel(index)
 local raid=GetNumRaidMembers and GetNumRaidMembers()or 0;local party=GetNumPartyMembers and GetNumPartyMembers()or 0
 local route=A.cfg and A.cfg.routing or defaults.routing
 if raid>0 then
  if not route.allowRaid then return end
 elseif party==0 and route.partyOnly then return end
 if index==1 then return'LOCAL'end
 if index==8 then return'NONE'end
 if index==4 then return raid>0 and'RAID'or(party>0 and'PARTY'or nil)end
 if index==2 and(raid>0 or party==0)or index==3 and raid==0 then return end
 return channels[index]
end
local function plain(text)
 text=tostring(text or''):gsub('[\r\n%z\001-\008\011\012\014-\031]',' ')
 if #text>240 then text=text:sub(1,240);while #text>0 and text:byte(-1)>=128 and text:byte(-1)<192 do text=text:sub(1,-2)end;if #text>0 and text:byte(-1)>=192 then text=text:sub(1,-2)end end
 return text
end
function A.Format(template,v,withTimer)
 local remaining=withTimer~=false and tonumber(v.remaining)or nil
 local text=tostring(template or'')
 if not remaining then
  text=text:gsub('(%s*)(%b())',function(space,part)return part:find('{remaining}',1,true)and''or space..part end)
  text=text:gsub('(%s*)(%b[])',function(space,part)return part:find('{remaining}',1,true)and''or space..part end)
  text=text:gsub('{remaining}%s*seconds?',''):gsub('{remaining}%s*s','')
 end
 return plain(text:gsub('{([%a]+)}',function(key)
  if key=='timer'then return remaining and(' ('..math.ceil(math.max(0,remaining))..'s)')or''end
  if key=='remaining'then return remaining and tostring(math.ceil(math.max(0,remaining)))or''end
  return tostring(v[key]or'')
 end):gsub('%s+',' '):match('^%s*(.-)%s*$'))
end
function A.Throttled(now)
 return now<nextSendAt
end
function A.Send(channel,message,preview,feedback,confirmedControl)
 message=plain(message)
 if preview then
  if message==''then return false end
  E.Print('Preview: '..message);return true
 end
 if not channel then return false end
 local text=channel~='NONE'and message~=''and(channel=='LOCAL'or SendChatMessage)
 local sound=feedback and tonumber(feedback.sound)
 local emote=feedback and feedback.emote
 local canSound=effects.SoundPaths[sound]and PlaySoundFile
 local canEmote=emote~=''and effects.EmoteLabels[emote]and DoEmote
 if not(text or canSound or canEmote)then return false end
 local now=GetTime()
 if not confirmedControl and A.Throttled(now)then return false,true end
 local groupMana=text and feedback and feedback.resource==1 and (channel=='PARTY'or channel=='RAID')
 local sent=not groupMana and canEmote and effects.PlayEmote(emote)
 if not sent and text then
  if channel=='LOCAL'then E.Print(message);sent=true
  else sent=pcall(SendChatMessage,message,channel)end
 end
 if groupMana then
  if not sent then return false end
  if canEmote then effects.PlayEmote(emote)end
 end
 if canSound and effects.PlaySound(sound)then sent=true end
 if sent then nextSendAt=now+minimumInterval end
 return not not sent
end
function A.Compile()
 A.rules={};A.potions={};local cfg=A.cfg
 local settings=cfg.announcements
 for _,kind in ipairs(A.Kinds)do
  if settings.types[kind]==true then
   A.rules[#A.rules+1]={kind=kind,channel=settings.channel,message=settings.message,timer=settings.timer}
  end
 end
 cfg.ccEnabled=#A.rules>0
 local seen={};for token in tostring(cfg.low.potionIds):gmatch('%d+')do local id=tonumber(token);if id>0 and not seen[id]and #A.potions<40 then seen[id]=true;A.potions[#A.potions+1]=id end end
end
function A.RuleMatches(rule,d)return rule.kind==d.locType end
function A.OnEffects(_,_,baseline)
 if not A.engine or not A.cfg then return end
 local api=A.engine.API.C_LossOfControl;local now=GetTime()
 for _,state in pairs(A.effects)do state.seen=false end
 for index=1,api.GetActiveLossOfControlDataCount()do local d=api.GetActiveLossOfControlData(index)
  if d then
   local key=d.locType;local state=A.effects[key]
   if not state then state={};A.effects[key]=state end
   state.seen=true
   local meta=A.interruptMeta
   if d.locType=='SCHOOL_INTERRUPT'and meta and meta.id==d.spellID and now-meta.time<1 then d.interruptID=meta.source;d.interruptName=meta.name end
   local name=GetSpellInfo(d.spellID)or tostring(d.spellID)
   if baseline or A.previewUntil or not E.ModuleEnabled('alerts')or not A.cfg.ccEnabled then state.delivered=true end
   if not state.delivered then
    for _,rule in ipairs(A.rules)do if A.RuleMatches(rule,d,name)then
     local channel=A.Channel(rule.channel or 4)
     if channel then
      local v={spell=d.interruptName or name,interrupted=name,type=A.StatusNames[d.locType]or d.locType,remaining=d.timeRemaining,
       school=CombatLog_String_SchoolString and CombatLog_String_SchoolString(d.lockoutSchool or 0)or''}
      local sent,suppressed=A.Send(channel,A.Format(rule.message,v,rule.timer),false)
      if sent or suppressed then state.delivered=true end
     end
     break -- highest matching rule owns this effect, even if its channel is unavailable
    end end
   end
  end
 end
 for key,state in pairs(A.effects)do if not state.seen then A.effects[key]=nil end end
 if (not A.VisualActive()or not A.controller or not A.controller.frame:IsShown())and api.HasTimedEffects()then A.Wake()end
end
function A.VisualActive()return A.cfg and E.ModuleEnabled('alerts')and A.cfg.loc.enabled~=false and not A.cfg.loc.layoutHidden and not A.failed end
local function manaPool()
 local current,maximum
 if UnitPower and UnitPowerMax then
  current,maximum=UnitPower('player',0),UnitPowerMax('player',0)
  if type(current)=='number' and type(maximum)=='number' and maximum>0 then return current,maximum end
 end
 if not UnitPowerType or UnitPowerType('player')==0 then return UnitMana('player'),UnitManaMax('player') end
 -- The native Druid bar exposes the hidden pool on clients without typed mana.
 local bar=PlayerFrameAlternateManaBar
 if bar and bar:IsShown() then return bar:GetValue(),select(2,bar:GetMinMaxValues()) end
end
local function lowState()
 local state=A.lowState
 if not state then state={last=-math.huge};A.lowState=state end
 return state
end
local function potionItems(state,manaRule)
 if state.potionSource==A.potions and state.manaRule==manaRule then return state.potionItems,state.potionSet end
 local items,set={},{}
 for _,id in ipairs(A.potions)do items[#items+1]=id;set[id]=true end
 if manaRule and #items==7 then
  local stock=true
  for token in defaults.low.potionIds:gmatch('%d+')do if not set[tonumber(token)]then stock=false;break end end
  if stock then
   local catalogue=E.ConsumableCatalogue
   local rejuvenation='2456 18253 22850 40087 44728'
   local additional=(catalogue and catalogue.mppot or ''):gsub(':%d+','')..' '..rejuvenation
   for token in additional:gmatch('%d+')do
    local id=tonumber(token)
    if not set[id]then items[#items+1]=id;set[id]=true end
   end
  end
 end
 state.potionSource,state.manaRule,state.potionItems,state.potionSet=A.potions,manaRule,items,set
 return items,set
end
-- Stock Wrath item effects for clients that expose only a spell name.
local manaPotionSpells={
 [2455]=437,[2456]=2370,[3385]=438,[3827]=2023,[6149]=11903,[13443]=17530,[13444]=17531,
 [18253]=22729,[18841]=17530,[22832]=28499,[22850]=28517,[23823]=67487,[28101]=17531,
 [31677]=38929,[31840]=17531,[31841]=17531,[31854]=17531,[31855]=17531,[32948]=28499,
 [33093]=67487,[33448]=43186,[33935]=28499,[34440]=45051,[40067]=28499,[40077]=53750,
 [40087]=53761,[42545]=67490,[43530]=28499,[43570]=28499,[44728]=61371,
}
function A.RefreshManaPotionSpells()
 local state=lowState()
 if state.spellSource~=A.potions then
  state.spellSource,state.potionSpells,state.mappedPotions=A.potions,{},{}
 end
 local items=potionItems(state,true)
 for _,id in ipairs(items)do
  if not state.mappedPotions[id]then
   local _,spell
   if GetItemSpell then _,spell=GetItemSpell(id)end
   spell=tonumber(spell)
   if not spell or spell<=0 then spell=manaPotionSpells[id]end
   if spell then
    state.potionSpells[spell]=state.potionSpells[spell]or id
    state.mappedPotions[id]=true
   end
  end
 end
end
local function playerInCombat()
 local combat=UnitAffectingCombat('player')
 return combat==true or combat==1
end
function A.ObserveManaPotion(spell,source)
 local state=A.lowState
 local item=state and state.potionSpells and state.potionSpells[spell]
 if item and (not source or source==UnitGUID('player'))and playerInCombat()then state.combatPotion=item end
end
function A.ClearManaPotion()
 if A.lowState then A.lowState.combatPotion=nil end
end
local function coolingPotion(state,manaRule,now,fighting)
 local items,set=potionItems(state,manaRule)
 if #items==0 then return end
 -- Wrath can hold a used potion on combat lockout before exposing its timer.
 if manaRule and fighting and set[state.combatPotion]then return state.combatPotion end
 local gcdStart,gcdDuration
 if GetSpellCooldown then gcdStart,gcdDuration=GetSpellCooldown(61304)end
 local function active(start,duration,enabled)
  if type(duration)~='number' or duration<=1.5 or type(start)~='number' then return false end
  if start==gcdStart and duration==gcdDuration then return false end
  -- The client can lock out another dose until combat ends before the timer starts.
  if fighting and (enabled==0 or enabled==false)then return true end
  return start>0 and start<=now and start+duration>now
 end
 if GetItemCooldown then
  for _,id in ipairs(items)do if active(GetItemCooldown(id))then return id end end
 end
 -- The carried slot can show a lockout when the item-ID query does not.
 if not(GetContainerNumSlots and GetContainerItemCooldown and (GetContainerItemID or GetContainerItemLink))then return end
 for bag=0,NUM_BAG_SLOTS or 4 do
  for slot=1,GetContainerNumSlots(bag)or 0 do
   local id=GetContainerItemID and GetContainerItemID(bag,slot)
   if not id and GetContainerItemLink then
    local link=GetContainerItemLink(bag,slot);id=link and tonumber(link:match('item:(%d+)'))
   end
   if id and set[id]and active(GetContainerItemCooldown(bag,slot))then return id end
  end
 end
end
function A.CheckLow(baseline,fromWatch)
 if not A.cfg then return end
 local s=A.cfg.low;local state=lowState()
 local manaRule=s.resource~=2 and s.resource~=3
 local channel,fighting
 if not(A.failed or A.waiting or not E.ModuleEnabled('alerts')or not s.enabled or A.previewUntil)then
  local dead=UnitIsDeadOrGhost('player')
  fighting=playerInCombat()
  if dead~=true and dead~=1 and (not s.combatOnly or fighting)then channel=A.Channel(s.channel)end
 end
 if A.WatchMana then A.WatchMana(manaRule and channel~=nil,fighting,fromWatch)end
 if not channel then state.wasLow=false;return end
 local current,maximum,label
 local threshold=manaRule and math.max(1,math.min(99,tonumber(s.manaThreshold)or 5))or s.threshold
 if s.resource==2 then current,maximum,label=UnitHealth('player'),UnitHealthMax('player'),'Health'
 elseif s.resource==3 then current,maximum=UnitMana('player'),UnitManaMax('player');label=select(2,UnitPowerType('player'))or'Power'
 else current,maximum=manaPool();label='Mana'
 end
 if type(current)~='number'or type(maximum)~='number'or maximum<=0 or current*100>=maximum*threshold then state.wasLow=false;return end
 local now=GetTime();local potion
 if manaRule or s.requirePotion then
  potion=coolingPotion(state,manaRule,now,fighting)
  if not potion then state.wasLow=false;return end
 end
 if baseline then
  -- The mana observer will sample again after startup and after casts settle.
  if not manaRule and not state.initialized then state.wasLow=true end
  state.initialized=true
  return
 end
 if not state.wasLow and now>=state.last+math.max(minimumInterval,tonumber(s.cooldown)or 60)then
  local v={resource=label,percent=math.floor(current/maximum*100),potion=potion and(GetItemInfo(potion)or tostring(potion))or'',type='Low resource'}
  local sent,suppressed=A.Send(channel,A.Format(s.message,v,false),false,s)
  if sent then state.last=now end
  if sent or suppressed and not manaRule then state.wasLow=true end
  if suppressed and manaRule and A.WatchMana then A.WatchMana(true,fighting,false,nextSendAt)end
 end
end
function A.Wake()
 A.driver:SetScript('OnUpdate',A.Tick)
end
function A.Tick(_,elapsed)
 A.elapsed=(A.elapsed or 0)+elapsed;if A.elapsed<.05 then return end;A.elapsed=0
 local timed=A.previewUntil and A.previewUntil<math.huge
 if timed and GetTime()>=A.previewUntil then A.Preview(false)end
 local api=A.engine and A.engine.API.C_LossOfControl
 local rendererRunning=A.VisualActive()and A.controller and A.controller.frame.isUpdating
 if api and not rendererRunning then api.RemoveExpiredEffects()end
 local outgoing=A.TickOutgoing and A.TickOutgoing(GetTime())
 if not outgoing and (not A.previewUntil or not timed)and(rendererRunning or not(api and api.HasTimedEffects()))then A.driver:SetScript('OnUpdate',nil)end
end
function A.Fail(message)
 if A.failed then return false,A.failed end
 A.failed=tostring(message);A.driver:SetScript('OnUpdate',nil)
 if A.ConfigureOutgoing then A.ConfigureOutgoing()end
 if A.ConfigureCastAnnouncements then A.ConfigureCastAnnouncements()end
 if A.ConfigureResourceEvents then A.ConfigureResourceEvents()end
 if A.engine then local t=A.engine.Modules.LossOfControlTracker;if t.frame then t.frame:UnregisterAllEvents()end;local c=A.engine.Modules.LossOfControlFrameMixin;if c.frame then c:DisableUpdate();c.frame:Hide()end end
 if A.ReleaseNative then A.ReleaseNative()end
 if A.RestoreLegacyInterrupt then A.RestoreLegacyInterrupt()end
 E.Print('Alerts stopped: '..A.failed..'. Original providers restored.');return false,A.failed
end
A.driver=CreateFrame('Frame')
end
