-- One sender for confirmed player-source interrupts and optional silence debuffs.
do
local E=EpochModsStormscion
local A=E.Alerts
local pending,recent={},{}
local pairWindow=.35
-- These silence debuffs and interrupt ranks are logged with separate IDs.
local family={
 [18425]=1766,[1767]=1766,[1768]=1766,[1769]=1766,[38768]=1766,
 [18469]=2139,[55021]=2139,[29443]=2139,
 [18498]=72,[1671]=72,[1672]=72,[29704]=72,
 [24259]=19647,
}
local function active()
 return A.cfg and A.cfg.outgoing.enabled and E.ModuleEnabled('alerts')and not A.failed and not A.waiting
end
function A.ConfigureOutgoing()
 wipe(pending);wipe(recent)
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
 return A.Send(channel,A.Format(template,data,false),preview)
end
local function prune(now)
 for key,event in pairs(recent)do if now-event.time>pairWindow then recent[key]=nil end end
end
local function handle(_,event,third,...)
 if not active()or A.previewUntil then return end
 local silence=event=='SPELL_AURA_APPLIED'
 local source,dest,enemy,id,ability,extraID,extraName
 if type(third)=='boolean'then
  source,dest,enemy=select(1,...),select(5,...),select(6,...)
  id,ability,extraID,extraName=select(9,...),select(10,...),select(12,...),select(13,...)
 else
  source,dest,enemy=third,select(3,...),select(4,...)
  id,ability,extraID,extraName=select(6,...),select(7,...),select(9,...),select(10,...)
 end
 local self=UnitGUID('player')
 if not self or source~=self or not dest or dest==self or type(id)~='number'then return end
 if silence then
  if extraID and extraID~='DEBUFF'then return end
  local category=A.cfg.loc.customAuras[id]or A.engine.Data.AURA_CC[id]
  if category~='SILENCE'and not(category==nil and id==34490)then return end
 end
 local now=GetTime()
 prune(now)
 local key=dest..':'..(family[id]or id)
 local previous=recent[key]
 if silence and (previous or pending[key])then return end
 if not silence then
  pending[key]=nil -- prefer the confirmed interrupted spell to its silence aura
  if previous and(previous.silence or previous.extraID==extraID)then return end
 end
 if A.Throttled(now)then return end
 local channel=A.Channel(A.cfg.outgoing.channel)
 if not channel then return end
 local data=values(id,ability,enemy,not silence and extraID or nil,not silence and extraName or nil,silence)
 if silence then
  pending[key]={time=now,channel=channel,data=data};A.Wake()
 elseif A.OutgoingMessage(channel,false,data,false)then
  recent[key]={time=now,extraID=extraID}
 end
end
local function dispatch(timestamp,event,...)
 if event=='SPELL_INTERRUPT'or(event=='SPELL_AURA_APPLIED'and A.cfg.outgoing.silence)then
  local ok,err=pcall(handle,timestamp,event,...)
  if not ok then A.Fail(err)end
 end
end
function A.OnOutgoingLog(...)
 if select('#',...)==0 and CombatLogGetCurrentEventInfo then return dispatch(CombatLogGetCurrentEventInfo())end
 return dispatch(...)
end
function A.TickOutgoing(now)
 for key,event in pairs(pending)do
  if now-event.time>=pairWindow then
   pending[key]=nil
   if active()and not A.previewUntil and A.cfg.outgoing.silence and A.Channel(A.cfg.outgoing.channel)==event.channel
    and A.OutgoingMessage(event.channel,true,event.data,false)then
    prune(now);recent[key]={time=now,silence=true}
   end
  end
 end
 return next(pending)~=nil
end
end

