-- Original-3.3.5 combat-log feed and selected spell readiness. No MSBT APIs.
do
local E=EpochModsStormscion
local M=E.TextDisplays
local incoming=M.NewFeed('incoming',12,184,20,19,15,86)
local outgoing=M.NewFeed('outgoing',12,184,20,19,15,86)
local ready=M.NewFeed('ready',4,208,36,30,16)
incoming.group,outgoing.group,ready.group='combat','combat','combat'
local logEvents={'COMBAT_LOG_EVENT_UNFILTERED'}
local readyEvents={'SPELL_UPDATE_COOLDOWN','UNIT_SPELLCAST_SUCCEEDED','SPELLS_CHANGED'}
local cfg,enabled
local batches,recordPool={},{}
local waiting=0
local watched={}
local nextReady
local alarm,alarmStep,scanCooldowns
local swingIcon=[[Interface\Icons\Ability_MeleeDamage]]
local types={
 SWING_DAMAGE='damage',ENVIRONMENTAL_DAMAGE='damage',
 RANGE_DAMAGE='damage',SPELL_DAMAGE='damage',SPELL_PERIODIC_DAMAGE='damage',DAMAGE_SHIELD='damage',DAMAGE_SPLIT='damage',
 SPELL_HEAL='heal',SPELL_PERIODIC_HEAL='heal',
 SWING_MISSED='miss',RANGE_MISSED='miss',SPELL_MISSED='miss',SPELL_PERIODIC_MISSED='miss',DAMAGE_SHIELD_MISSED='miss',
}
local labels={MISS='Miss',DODGE='Dodge',PARRY='Parry',BLOCK='Block',RESIST='Resist',ABSORB='Absorb',
 IMMUNE='Immune',DEFLECT='Deflect',EVADE='Evade',REFLECT='Reflect'}
local function render(feed,kind,amount,extra,icon,crit,sample)
 local r,g,b,value
 if kind=='heal'then r,g,b=.39,1,.52;value='+'..amount
 elseif kind=='damage'then
  if feed==incoming then r,g,b=1,.33,.27;value='-'..amount
  else r,g,b=1,.82,.3;value=tostring(amount)end
 else r,g,b=.86,.88,.92;value=type(_G[amount])=='string'and _G[amount]or labels[amount]end
 if not value then return end
 if cfg.extras and extra>0 then
  value=value..' |cffb8c0c9'..extra..(kind=='heal'and ' overheal'or ' overkill')..'|r'
 end
 M.Show(feed,value,icon,nil,r,g,b,nil,crit,sample)
end
local function release(key,record)
 batches[key]=nil;waiting=waiting-1;record.icon=nil;recordPool[#recordPool+1]=record
end
local function queue(feed,event,spell,crit,kind,amount,extra,icon)
 local key=(feed==incoming and 'i:'or 'o:')..event..':'..(spell or 0)..(crit and ':1'or ':0')
 local record=batches[key]
 if record then record.amount=record.amount+amount;record.extra=record.extra+extra;return end
 if waiting>=48 then return end
 record=table.remove(recordPool)or{}
 local delay=feed==outgoing and .30 or kind=='heal'and .32 or .20
 record.at=GetTime()+delay;record.feed,record.kind,record.crit=feed,kind,crit
 record.amount,record.extra,record.icon=amount,extra,icon
 batches[key]=record;waiting=waiting+1;M.Wake()
end
local function number(value)return type(value)=='number'and value>0 and math.floor(value)or 0 end
local function accept(feed,event,...)
 local kind=types[event];local spell,amount,extra,crit
 if event=='SWING_DAMAGE'then amount,extra,crit=select(1,...),select(2,...),select(7,...)
 elseif event=='ENVIRONMENTAL_DAMAGE'then amount,extra,crit=select(2,...),select(3,...),select(8,...)
 elseif event=='SWING_MISSED'then amount=...
 else
  spell=...
  amount=select(4,...)
  if kind~='miss'then extra=select(5,...);crit=select(kind=='heal'and 7 or 10,...)end
 end
 local icon
 if (feed==outgoing or cfg.icons)and type(spell)=='number'then icon=select(3,GetSpellInfo(spell))
 elseif (feed==outgoing or cfg.icons)and event:sub(1,6)=='SWING_'then icon=swingIcon end
 if kind=='miss'then
  if cfg.outcomes and type(amount)=='string'then render(feed,kind,amount,0,icon,false)end
 elseif type(amount)=='number'and amount>0 then
  queue(feed,event,spell,crit==true or crit==1,kind,number(amount),number(extra),icon)
 end
end
local function dispatch(_,event,source,...)
 if not types[event]then return end
 local player=UnitGUID('player')
 if not player then return end
 if type(source)=='boolean'then
  local sourceGUID,destination=select(1,...),select(5,...)
  if cfg.incoming and destination==player then accept(incoming,event,select(9,...))
  elseif cfg.outgoing and sourceGUID==player and destination and destination~=player then accept(outgoing,event,select(9,...))end
 else
  local destination=select(3,...)
  if cfg.incoming and destination==player then accept(incoming,event,select(6,...))
  elseif cfg.outgoing and source==player and destination and destination~=player then accept(outgoing,event,select(6,...))end
 end
end
function M.CombatLog(...)
 if not enabled or M.preview.combat then return end
 if select('#',...)==0 and CombatLogGetCurrentEventInfo then return dispatch(CombatLogGetCurrentEventInfo())end
 return dispatch(...)
end
local function loadWatched()
 wipe(watched)
 if not enabled or not cfg.ready or not GetSpellCooldown then return end
 for token in (cfg.readySpells or ''):gmatch('%d+')do
  local id=tonumber(token);local name,_,icon=GetSpellInfo(id)
  if name and not watched[name]then
   local start,duration=GetSpellCooldown(name)
   if type(start)=='number'and type(duration)=='number'then
    watched[name]={icon=icon}
   end
  end
 end
end
local function scheduleReady(when)
 if nextReady==when and alarm and alarm:IsPlaying()then return end
 nextReady=when
 if alarm and alarm:IsPlaying()then alarm:Stop()end
 if not when then return end
 if not alarm and M.driver.CreateAnimationGroup then
  alarm=M.driver:CreateAnimationGroup()
  alarmStep=alarm:CreateAnimation('Alpha')
  alarmStep:SetChange(0)
  alarm:SetScript('OnFinished',function()
   nextReady=nil;scanCooldowns(GetTime(),false)
  end)
 end
 if alarm then
  alarmStep:SetDuration(math.max(.03,when-GetTime()))
  alarm:Play()
 else M.Wake()end
end
scanCooldowns=function(now,baseline)
 local nextScan
 local gcdStart,gcdLength=GetSpellCooldown(61304)
 for name,entry in pairs(watched)do
  local start,duration,usable=GetSpellCooldown(name)
  if type(start)=='number'and type(duration)=='number'and usable~=0 and usable~=false then
   local ends=start+duration
   local gcd=duration<=1.5 or(gcdLength and gcdLength>0 and start==gcdStart and math.abs(duration-gcdLength)<.01)
   if start>0 and ends>now and (not gcd or entry.ends)then entry.ends=ends
   elseif entry.ends then
    if not baseline and not M.preview.combat then
     M.Show(ready,name,entry.icon,nil,.96,.87,.58)
    end
    entry.ends=nil
   end
   if entry.ends then nextScan=math.min(nextScan or entry.ends,entry.ends)end
  else entry.ends=nil end
 end
 scheduleReady(nextScan and math.max(now+.06,nextScan+.025))
end
function M.CombatEvent(event,unit)
 if not enabled or not cfg.ready then return end
 if event=='SPELLS_CHANGED'then loadWatched();scanCooldowns(GetTime(),true)
 elseif event=='SPELL_UPDATE_COOLDOWN'then scanCooldowns(GetTime(),false)
 elseif unit=='player'and next(watched)then
  local now=GetTime();scheduleReady(math.min(nextReady or now+.09,now+.09))
 end
end
function M.CombatTick(now)
 if not enabled then return false end
 if not alarm and nextReady and now>=nextReady then scanCooldowns(now,false)end
 for key,record in pairs(batches)do
  if now>=record.at then
   if not M.preview.combat then render(record.feed,record.kind,record.amount,record.extra,record.icon,record.crit)end
   release(key,record)
  end
 end
 return waiting>0 or(not alarm and nextReady~=nil)
end
function M.ApplyCombat(settings)
 cfg=settings;enabled=cfg.enabled==true and not E.CombatTextLoader
 for key,record in pairs(batches)do release(key,record)end
 scheduleReady(nil)
 for _,feed in ipairs({incoming,outgoing,ready})do M.Clear(feed)end
 M.Place(incoming,cfg.incomingX,cfg.incomingY,cfg.scale)
 M.Place(outgoing,cfg.outgoingX,cfg.outgoingY,cfg.scale)
 M.Place(ready,cfg.readyX,cfg.readyY,cfg.scale,10)
 M.Register(logEvents,enabled and(cfg.incoming or cfg.outgoing))
 loadWatched()
 local watch=next(watched)~=nil
 M.Register(readyEvents,enabled and cfg.ready and (watch or (cfg.readySpells or '')~=''))
 if watch then scanCooldowns(GetTime(),true)end
end
function M.PreviewCombat()
 M.Clear(incoming);M.Clear(outgoing);M.Clear(ready)
 if cfg.incoming or not cfg.enabled then
  render(incoming,'damage',33,0,nil,false,true)
  render(incoming,'heal',125,0,nil,false,true)
  render(incoming,'damage',267,0,nil,true,true)
 end
 if cfg.outgoing or not cfg.enabled then
  render(outgoing,'damage',486,0,swingIcon,true,true)
  render(outgoing,'heal',210,0,[[Interface\Icons\Spell_Holy_FlashHeal]],false,true)
 end
 if cfg.ready or not cfg.enabled then
  M.Show(ready,'Power Word: Shield',[[Interface\Icons\Spell_Holy_PowerWordShield]],nil,.96,.87,.58,nil,nil,true)
 end
end
end

