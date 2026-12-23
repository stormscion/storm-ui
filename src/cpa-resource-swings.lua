-- Original 30300 combat-log arguments; no simulation of unobserved attacks.
do
local E=EpochModsStormscion;local R=E and E.Resources;local L=R and R.TimerLanes
if not L then return end
local function state()return{duration=0,expires=0}end
local function unit()return{main=state(),off=state(),ranged=state()}end
local S={player=unit(),target=unit()};R.Swings=S
local keys=L.keys
local events={'COMBAT_LOG_EVENT_UNFILTERED','UNIT_ATTACK_SPEED','UNIT_RANGEDDAMAGE','PLAYER_TARGET_CHANGED',
 'PLAYER_EQUIPMENT_CHANGED','UPDATE_SHAPESHIFT_FORM','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_LEAVE_COMBAT',
 'UNIT_SPELLCAST_START','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_CHANNEL_STOP',
 'UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_FAILED','UNIT_SPELLCAST_INTERRUPTED','STOP_AUTOREPEAT_SPELL','UNIT_HEALTH'}
local function positive(v)return type(v)=='number'and v>0 and v<60 and v or nil end
local function invalidate(h)h.duration=0;h.expires=0;h.ready=nil end
local function clear(u,reason)
 for _,key in ipairs({'main','off','ranged'})do invalidate(u[key])end
 u.lastSwing=nil;u.mode=nil;u.extraCount=nil;u.rangeCastObserved=nil;u.castName=nil;u.castEnd=nil;u.channeling=nil;u.reason=reason
end
local function speed(unit,kind)
 if kind=='ranged'then return UnitRangedDamage and positive(UnitRangedDamage(unit))end
 if not UnitAttackSpeed then return end
 local main,off=UnitAttackSpeed(unit);if kind=='off'then return positive(off)end;return positive(main)
end
local function start(u,kind,duration,now)
 if not positive(duration)then invalidate(u[kind]);u.mode=kind;u.reason='Attack speed unavailable';return end
 local h=u[kind];h.cycle=(h.cycle or 0)+1;h.duration=duration;h.expires=now+duration;h.kind=kind;h.tag='swing';h.ready=nil;u.mode=kind;u.reason=nil
end
function S.PlayerBarHidden()
 if not L.config or L.config.hideCatSwing==false or not UnitClass
  or select(2,UnitClass('player'))~='DRUID' or UnitHasVehicleUI and UnitHasVehicleUI('player')then return false end
 local form=GetShapeshiftFormID and GetShapeshiftFormID()
 if form then return form==1 end
 return UnitPowerType and UnitPowerType('player')==3
end
function S.Get(unit,now)
 local u=S[unit];if not S.enabled or not u or not u.mode then return end
 if unit=='player'and S.PlayerBarHidden()then return end
 local h=u[u.mode]
 if not h or h.duration<=0 then return end
 if h.expires>now then return h end
 if u.castEnd and u.castEnd>now then return end
 if unit=='player'and u.mode=='main'then h.ready=true;return h end
end
local function respeed(unit,u,now)
 for _,kind in ipairs({'main','off','ranged'})do
  local h=u[kind];local value=speed(unit,kind)
  if h.expires and h.expires>now then
   if value and h.duration and value~=h.duration then
    h.expires=now+math.max(0,h.expires-now)*value/h.duration;h.duration=value
   elseif not value then invalidate(h)end
  end
 end
end
local function syncTarget()
 local guid=UnitGUID and UnitGUID('target')
 if guid~=S.target.guid then
  clear(S.target,'Waiting for an observed target attack');S.target.guid=guid
  clear(S.player,'Target changed')
 end
end
local function observedCast(unit,channeling,spell,now)
 local api=channeling and UnitChannelInfo or not channeling and UnitCastingInfo
 if not api then return false end
 local name,_,_,_,startMS,endMS=api(unit)
 if name and (not spell or name==spell) and type(startMS)=='number'and type(endMS)=='number'
  and endMS>startMS and endMS>now*1000 then return name,endMS/1000 end
end
local function finishCast(unit,u,name,now,restart)
 if not u or not u.castName or name and name~=u.castName then return false end
 u.castName,u.castEnd,u.channeling=nil,nil,nil
 if restart and u.mode and u[u.mode].duration>0 then
  local mode=u.mode
  for _,kind in ipairs({'main','off','ranged'})do
   if u[kind].duration>0 then start(u,kind,speed(unit,kind),now)end
  end
  u.mode=mode
 end
 return true
end
local function parried(u,now,unit)
 local main,off=u.main,u.off
 local h=main.expires>now and main or nil
 if off.expires>now and(not h or off.expires<h.expires)then h=off end
 if not h then return end
 if unit=='target'then clear(u,'Target parry: waiting for resynchronization');return end
 local remaining=h.expires-now
 if remaining>.2*h.duration then h.expires=now+math.max(.2*h.duration,remaining-.4*h.duration)end
end
local function whiteHit(u,unit,stamp,event,now,...)
 if u.extraCount and u.extraCount>0 and type(stamp)=='number'and stamp-(u.extraAt or 0)>=0 and stamp-u.extraAt<.05 then
  u.extraCount=u.extraCount-1;return
 end
 local main,off;if UnitAttackSpeed then main,off=UnitAttackSpeed(unit)end
 main,off=positive(main),positive(off)
 local flag=select(event=='SWING_DAMAGE'and 10 or 2,...)
 local kind='main'
 if flag==true then kind='off'
 elseif off and type(flag)~='boolean'then
  -- Stock 3.3.5 omits a hand flag. Do not let an offhand hit reset mainhand.
  invalidate(u.main);u.mode='main';u.reason='Dual-wield hand unavailable in this combat log';return
 end
 local duration=kind=='off'and off or main
 if not duration and kind=='main'then
  local delta=u.lastSwing and now-u.lastSwing;duration=positive(delta)
 end
 u.lastSwing=now;start(u,kind,duration,now)
 -- The displayed player/target melee source follows mainhand only.
 if kind=='off'then u.mode='main'end
end
local queuedNames={}
for _,id in ipairs({78,845,6807,2973})do local name=GetSpellInfo(id);if name then queuedNames[name]=true end end
local function rangedSpell(name)return name and(name==GetSpellInfo(75)or name==GetSpellInfo(5019))end
function S.CombatLog(stamp,event,srcGUID,srcName,srcFlags,dstGUID,dstName,dstFlags,...)
 if not S.enabled then return end
 local now=GetTime();local u,unit
 if S.wantPlayer and srcGUID==S.player.guid then u,unit=S.player,'player'
 elseif S.wantTarget and srcGUID==S.target.guid and srcGUID then u,unit=S.target,'target'end
 local changed=false
 if event=='UNIT_DIED'then
  if dstGUID==S.player.guid then clear(S.player,'Dead');changed=true end
  if dstGUID==S.target.guid then clear(S.target,'Dead');changed=true end
 elseif(event=='SWING_MISSED'and(...)=='PARRY')or(event=='SPELL_MISSED'and select(4,...)=='PARRY')then
  if dstGUID==S.player.guid then parried(S.player,now,'player');changed=true elseif dstGUID==S.target.guid then parried(S.target,now,'target');changed=true end
 end
 if not u then return changed end
 if event=='SPELL_EXTRA_ATTACKS'then u.extraAt=stamp;u.extraCount=tonumber(select(4,...))or 0
 elseif event=='SWING_DAMAGE'or event=='SWING_MISSED'then whiteHit(u,unit,stamp,event,now,...);changed=true
 elseif event=='RANGE_DAMAGE'or event=='RANGE_MISSED'then
  if not u.rangeCastObserved then start(u,'ranged',speed(unit,'ranged'),now);changed=true end
 elseif unit=='player'and(event=='SPELL_DAMAGE'or event=='SPELL_MISSED')then
  local _,name=...;if queuedNames[name]then start(u,'main',speed('player','main'),now);changed=true end
 end
 return changed
end
function S.HandleEvent(_,event,unit,spell,...)
 if not S.enabled then return end
 local now=GetTime()
 if event:sub(1,5)=='UNIT_'and unit~='player'and unit~='target'then return end
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then if not S.CombatLog(unit,spell,...)then return end
 elseif event=='PLAYER_TARGET_CHANGED'then syncTarget()
 elseif event=='PLAYER_ENTERING_WORLD'then
  clear(S.player,'Waiting for an observed attack');S.player.guid=UnitGUID('player');syncTarget()
  S.playerForm=GetShapeshiftForm and GetShapeshiftForm()
 elseif event=='PLAYER_EQUIPMENT_CHANGED'then if unit==16 or unit==17 or unit==18 then clear(S.player,'Weapon changed')end
 elseif event=='UPDATE_SHAPESHIFT_FORM'then
  local form=GetShapeshiftForm and GetShapeshiftForm()
  if form~=nil and form==S.playerForm then return end
  S.playerForm=form;clear(S.player,'Form changed')
 elseif event=='PLAYER_REGEN_ENABLED'then clear(S.player,'Combat ended');clear(S.target,'Combat ended')
 elseif event=='PLAYER_LEAVE_COMBAT'then
  if S.player.mode~='main'then return end
  clear(S.player,'Auto attack stopped')
 elseif event=='UNIT_ATTACK_SPEED'or event=='UNIT_RANGEDDAMAGE'then if S[unit]then respeed(unit,S[unit],now)end
 elseif event=='UNIT_HEALTH'then if S[unit]and UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit)then clear(S[unit],'Dead')else return end
 elseif event=='STOP_AUTOREPEAT_SPELL'then invalidate(S.player.ranged);S.player.rangeCastObserved=nil
 elseif event=='UNIT_SPELLCAST_START'or event=='UNIT_SPELLCAST_DELAYED'or event=='UNIT_SPELLCAST_CHANNEL_START'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'then
  local u=S[unit]
  local channeling=event=='UNIT_SPELLCAST_CHANNEL_START'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'
  if not u or not (unit=='player'and S.wantPlayer or unit=='target'and S.wantTarget)or rangedSpell(spell)then return end
  local name,ends=observedCast(unit,channeling,spell,now)
  if not name then return end
  u.castName,u.castEnd,u.channeling=name,ends,channeling
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'and unit=='player'and rangedSpell(spell)then
  S.player.rangeCastObserved=true;start(S.player,'ranged',speed('player','ranged'),now)
 elseif event=='UNIT_SPELLCAST_SUCCEEDED'then
  local u=S[unit]
  -- Success without an observed cast is typically an instant spell.
  if not u or u.channeling or not u.castEnd or now<u.castEnd-.25 or now>u.castEnd+.75
   or not finishCast(unit,u,spell,now,true)then return end
 elseif event=='UNIT_SPELLCAST_CHANNEL_STOP'then
  local u=S[unit]
  if not u or not u.channeling or not finishCast(unit,u,spell,now,now>=u.castEnd-.15)then return end
 elseif event=='UNIT_SPELLCAST_FAILED'or event=='UNIT_SPELLCAST_INTERRUPTED'then
  if not finishCast(unit,S[unit],spell,now,false)then return end
 end
 if L.enabled then L.Tick(now);R.LaneAPI.Wake()end
 if R.HorizontalTimers then R.HorizontalTimers.Wake()end
end
function S.Configure()
 local c=L.config;local wantPlayer,wantTarget=false,false
 if L.enabled and not R.IsDisplaySuspended()then for _,key in ipairs(keys)do
  local source=c[key..'Source']
  if source==9 then wantPlayer=true elseif source==10 then wantTarget=true
  elseif source==8 then for _,item in ipairs(c[key..'Items']or{})do if item.type=='timer'then
   if item.source==9 then wantPlayer=true elseif item.source==10 then wantTarget=true end
  end end end
 end end
 local horizontal=R.HorizontalTimers
 if horizontal and horizontal.BlocksResources then
  wantPlayer=wantPlayer and not horizontal.BlocksResources(9)
  wantTarget=wantTarget and not horizontal.BlocksResources(10)
 end
 if horizontal and not(UnitIsDeadOrGhost and UnitIsDeadOrGhost('player'))then
  wantPlayer=wantPlayer or horizontal.Replaces(9)
  wantTarget=wantTarget or horizontal.Replaces(10)
 end
 local enabled=wantPlayer or wantTarget
 if S.enabled~=enabled or S.wantPlayer~=wantPlayer or S.wantTarget~=wantTarget then
  S.enabled=enabled;S.wantPlayer=wantPlayer;S.wantTarget=wantTarget
  if enabled then
   S.player.guid=UnitGUID('player');syncTarget()
   S.playerForm=GetShapeshiftForm and GetShapeshiftForm()
   if not S.driver then S.driver=CreateFrame('Frame');S.driver:SetScript('OnEvent',S.HandleEvent)end
   S.driver:UnregisterAllEvents();for _,event in ipairs(events)do S.driver:RegisterEvent(event)end
  else
   if S.driver then S.driver:UnregisterAllEvents()end
   clear(S.player,'Disabled');clear(S.target,'Disabled')
  end
 end
end
local apply=L.Apply
L.Apply=function(...)local a,b=apply(...);S.Configure();return a,b end
end
