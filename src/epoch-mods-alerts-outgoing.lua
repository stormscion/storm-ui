-- One sender for confirmed player-source interrupts and optional silence debuffs.
do
local E=EpochModsStormscion
local A=E.Alerts
local pending,recent,silenceChat={}, {}, {}
local pairWindow=.35
local indicator={duration=0,displayType=1}
-- These silence debuffs and interrupt ranks are logged with separate IDs.
local family={
 [18425]=1766,[1767]=1766,[1768]=1766,[1769]=1766,[38768]=1766,
 [18469]=2139,[55021]=2139,[29443]=2139,
 [18498]=72,[1671]=72,[1672]=72,[29704]=72,
 [19244]=19647,[24259]=19647,
}
function A.ParseControlLog(_,_,third,...)
 if type(third)~='boolean'then
  return third,select(3,...),select(4,...),select(6,...),select(7,...),
   select(9,...),select(10,...),select(11,...)
 end
 -- Clients with hideCaster can report flags with or without raid flags.
 if type(select(4,...))=='string'then
  return select(1,...),select(4,...),select(5,...),select(7,...),select(8,...),
   select(10,...),select(11,...),select(12,...)
 end
 return select(1,...),select(5,...),select(6,...),select(9,...),select(10,...),
  select(12,...),select(13,...),select(14,...)
end
local function active()
 return A.cfg and A.cfg.outgoing.enabled and E.ModuleEnabled('alerts')and not A.failed and not A.waiting
end
function A.ConfigureOutgoing()
 wipe(pending);wipe(recent);wipe(silenceChat)
 indicator.expirationTime=nil
 if active()then A.driver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
 else A.driver:UnregisterEvent('COMBAT_LOG_EVENT_UNFILTERED')end
end
local function values(abilityID,ability,enemy,interruptedID,interrupted,isSilence)
 ability=ability or GetSpellInfo(abilityID)or(isSilence and'Silence'or'Interrupt')
 return{ability=ability,spell=ability,enemy=enemy or'the target',
  interrupted=interrupted or(interruptedID and GetSpellInfo(interruptedID))or'unknown spell',
  type=isSilence and'silence'or'interrupt'}
end
function A.OutgoingMessage(channel,isSilence,data,preview)
 local cfg=A.cfg.outgoing
 local template=isSilence and cfg.silenceMessage or cfg.message
 return A.Send(channel,A.Format(template,data,false),preview,nil,true)
end
local function prune(now)
 for key,event in pairs(recent)do if now-event.time>pairWindow then recent[key]=nil end end
 for spell,time in pairs(silenceChat)do if now-time>2*pairWindow then silenceChat[spell]=nil end end
end
local function confirm(id,group,silence,now)
 local kind=silence and 'SILENCE'or'SCHOOL_INTERRUPT'
 if not A.cfg.outgoing.icon or not A.VisualActive()or A.cfg.loc.displayTypeByKind[kind]==0 then return end
 if indicator.expirationTime and indicator.group==group and now-indicator.startTime<=pairWindow
  and (silence or not indicator.silence)then return end
 local _,icon=A.engine.Compat:GetSpellInfo(id)
 indicator.group,indicator.silence=group,silence
 indicator.iconTexture=icon or A.engine.Compat.FALLBACK_ICON
 indicator.label=silence and 'Silenced target'or'Interrupted target'
 indicator.startTime,indicator.expirationTime=now,now+1.3
 indicator.revision=(indicator.revision or 0)+1
 A.controller:UpdateDisplay(false)
end
function A.OutgoingIndicator(now)
 if indicator.expirationTime and now<indicator.expirationTime then return indicator end
end
local function handle(timestamp,event,...)
 if not active()or A.previewUntil then return end
 local silence=event~='SPELL_INTERRUPT'
 local source,dest,enemy,id,ability,extraID,extraName=A.ParseControlLog(timestamp,event,...)
 if not source or not dest or type(id)~='number'or id<=0 then return end
 if silence then
  if extraID and extraID~='DEBUFF'then return end
  local category=A.cfg.loc.customAuras[id]or A.engine.Data.AURA_CC[id]
  if category~='SILENCE'then return end
 end
 local self=UnitGUID('player')
 if not self or dest==self then return end
 if source~=self and not(UnitExists and UnitExists('pet')and source==UnitGUID('pet'))then return end
 local now=GetTime()
 prune(now)
 local group=family[id]or id
 local key=dest..':'..group
 local previous=recent[key]
 if silence and (previous or pending[key])then return end
 if not silence then
  pending[key]=nil -- prefer the confirmed interrupted spell to its silence aura
  if previous and(previous.silence or previous.extraID==extraID)then return end
 end
 local channel=A.Channel(A.cfg.outgoing.channel)
 local data=values(id,ability,enemy,not silence and extraID or nil,not silence and extraName or nil,silence)
 if silence then
  pending[key]={time=now,channel=channel,data=data,id=id,group=group};A.Wake()
 else
  recent[key]={time=now,extraID=extraID}
  confirm(id,group,false,now)
  if channel and A.OutgoingMessage(channel,false,data,false)then silenceChat[group]=now end
 end
end
local function dispatch(timestamp,event,...)
 if event=='SPELL_INTERRUPT'or((event=='SPELL_AURA_APPLIED'or event=='SPELL_AURA_REFRESH')
   and (A.cfg.outgoing.silence or A.cfg.outgoing.icon))then
  local ok,err=pcall(handle,timestamp,event,...)
  if not ok then A.Fail(err)end
 end
end
function A.OnOutgoingLog(...)
 if select('#',...)==0 and CombatLogGetCurrentEventInfo then return dispatch(CombatLogGetCurrentEventInfo())end
 return dispatch(...)
end
function A.TickOutgoing(now)
 if not next(pending)then return false end
 prune(now)
 for key,event in pairs(pending)do
  if now-event.time>=pairWindow then
   pending[key]=nil
   if active()and not A.previewUntil then
    recent[key]={time=now,silence=true}
    confirm(event.id,event.group,true,now)
    -- A group silence can apply to several mobs in a single cast.
    local previous=silenceChat[event.group]
    if A.cfg.outgoing.silence and event.channel and(not previous or math.abs(previous-event.time)>pairWindow)
     and A.Channel(A.cfg.outgoing.channel)==event.channel
     and A.OutgoingMessage(event.channel,true,event.data,false)then silenceChat[event.group]=event.time end
   end
  end
 end
 return next(pending)~=nil
end
end

