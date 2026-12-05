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
 outgoing={enabled=false,channel=4,message='Interrupted {enemy}: {interrupted} ({ability})',silence=false,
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
function A.Send(channel,message,preview,feedback)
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
 if A.Throttled(now)then return false,true end
 local sent=canEmote and effects.PlayEmote(emote)
 if not sent and text then
  if channel=='LOCAL'then E.Print(message);sent=true
  else sent=pcall(SendChatMessage,message,channel)end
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
function A.CheckLow(baseline)
 if not A.cfg then return end
 local s=A.cfg.low;local state=A.lowState or{last=-math.huge};A.lowState=state
 if A.failed or A.waiting or not E.ModuleEnabled('alerts')or not s.enabled or A.previewUntil then state.wasLow=false;return end
 local dead=UnitIsDeadOrGhost('player');local fighting=s.combatOnly and UnitAffectingCombat('player')
 if dead==true or dead==1 or(s.combatOnly and fighting~=true and fighting~=1)then state.wasLow=false;return end
 local channel=A.Channel(s.channel)
 if not channel then state.wasLow=false;return end
 local current,maximum,label
 local manaRule=s.resource~=2 and s.resource~=3
 local threshold=manaRule and math.max(1,math.min(99,tonumber(s.manaThreshold)or 5))or s.threshold
 if s.resource==2 then current,maximum,label=UnitHealth('player'),UnitHealthMax('player'),'Health'
 elseif s.resource==3 then current,maximum=UnitMana('player'),UnitManaMax('player');label=select(2,UnitPowerType('player'))or'Power'
 else
  if UnitPower and UnitPowerMax then current,maximum=UnitPower('player',0),UnitPowerMax('player',0)
  elseif not UnitPowerType or UnitPowerType('player')==0 then current,maximum=UnitMana('player'),UnitManaMax('player')end
  label='Mana'
 end
 if type(current)~='number'or type(maximum)~='number'or maximum<=0 or current*100>=maximum*threshold then state.wasLow=false;return end
 local now=GetTime();local potion
 if manaRule or s.requirePotion then
  for _,id in ipairs(A.potions)do local start,duration=GetItemCooldown(id)
   if type(start)=='number'and start>0 and type(duration)=='number'and duration>1.5 and start+duration>now then potion=id;break end
  end
  if not potion then state.wasLow=false;return end
 end
 if baseline then if not state.initialized then state.wasLow=true end;state.initialized=true;return end
 if not state.wasLow and now>=state.last+math.max(minimumInterval,tonumber(s.cooldown)or 60)then
  local v={resource=label,percent=math.floor(current/maximum*100),potion=potion and(GetItemInfo(potion)or tostring(potion))or'',type='Low resource'}
  local sent,suppressed=A.Send(channel,A.Format(s.message,v,false),false,s)
  if sent then state.last=now end
  if sent or suppressed then state.wasLow=true end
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
