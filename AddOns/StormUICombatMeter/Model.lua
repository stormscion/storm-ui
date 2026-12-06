-- Wrath combat log accounting. Totals are independent of formatting and the window.
local E=EpochModsStormscion
local L=E.CombatMeterLoader
local M={roster={},pets={},guardians={},units={},revision=0}
E.CombatMeter=M
local max, min=math.max,math.min
local MAX_ACTORS,MAX_SPELLS,MAX_SUMMONS=80,96,96
local OTHER=-1
local damageEvents={SWING_DAMAGE=true,RANGE_DAMAGE=true,SPELL_DAMAGE=true,
 SPELL_PERIODIC_DAMAGE=true,DAMAGE_SHIELD=true}
local missEvents={SWING_MISSED=true,RANGE_MISSED=true,SPELL_MISSED=true,
 SPELL_PERIODIC_MISSED=true,DAMAGE_SHIELD_MISSED=true}
local healEvents={SPELL_HEAL=true,SPELL_PERIODIC_HEAL=true}
local friendlyFlag=COMBATLOG_OBJECT_REACTION_FRIENDLY or 16
local petFlags=(COMBATLOG_OBJECT_TYPE_PET or 4096)+(COMBATLOG_OBJECT_TYPE_GUARDIAN or 8192)
local band=bit and bit.band
local function has(flags,mask)return band and type(flags)=='number'and band(flags,mask)~=0 end

local function segment(name)
 return {name=name,actors={},damage=0,healing=0,duration=0,count=0}
end

function M.Changed()
 M.revision=M.revision+1
 if M.Wake then M.Wake()end
end

function M.Resolve(guid)
 if not guid then return end
 local guardian=M.guardians[guid]
 return M.roster[guid]or M.roster[M.pets[guid]]or(guardian and M.roster[guardian.owner])
end

local function summon(guid,owner,now)
 local links=M.guardians
 local record=links[guid]
 if record then record.owner=owner;record.time=now;return end
 local count,oldest,oldestTime=0,nil,math.huge
 for id,link in pairs(links)do
  if now-link.time>300 then links[id]=nil
  else
   count=count+1
   if link.time<oldestTime then oldest,oldestTime=id,link.time end
  end
 end
 if count>=MAX_SUMMONS then links[oldest]=nil end
 links[guid]={owner=owner,time=now}
end

local function higherPeak(peak,amount,critical)
 return not peak or amount>peak.total or amount==peak.total and critical and not peak.critical
end

local function add(seg,owner,kind,spell,name,value,extra,isPet,critical)
 seg[kind]=seg[kind]+value
 local guid=owner.guid
 local actor=seg.actors[guid]
 if not actor then
  if seg.count>=MAX_ACTORS then return end
  seg.count=seg.count+1
  actor={guid=guid,name=owner.name,class=owner.class,className=owner.className,role=owner.role,damage=0,healing=0,
   overkill=0,overheal=0,petDamage=0,petHealing=0,damageSpells={},healingSpells={},damageCount=0,healCount=0}
  seg.actors[guid]=actor
 end
 actor[kind]=actor[kind]+value
 local spells,count
 if kind=='damage'then
  actor.overkill=actor.overkill+extra
  if isPet then actor.petDamage=actor.petDamage+value end
  spells,count=actor.damageSpells,'damageCount'
 else
  actor.overheal=actor.overheal+extra
  if isPet then actor.petHealing=actor.petHealing+value end
  spells,count=actor.healingSpells,'healCount'
 end
 local damage=kind=='damage'
 local peakKey=damage and 'peakDamage'or 'peakHealing'
 -- Biggest hit uses the logged damage amount. Totals use effective damage.
 local peakAmount=damage and value+extra or value
 local peak=actor[peakKey]
 if peakAmount>0 and higherPeak(peak,peakAmount,critical)then
  if not peak then peak={};actor[peakKey]=peak end
  peak.total,peak.id,peak.name,peak.critical=peakAmount,spell,name,critical
 end
 if value<=0 then return end
 local row=spells[spell]
 if not row then
  if actor[count]>=MAX_SPELLS then spell,name=OTHER,nil;row=spells[spell]
  else actor[count]=actor[count]+1 end
  if not row then row={id=spell,name=name,total=0};spells[spell]=row end
 end
 row.total=row.total+value
end

function M.FightTime(now)
 if not M.pull then return 0 end
 if M.fighting then return max(0,now-M.started)end
 return M.pull.duration
end

function M.EndPull(now)
 if not M.fighting then return end
 local duration=max(0,min(now,max(M.lastHostile,M.lastAction,M.combatSeen or 0))-M.started)
 M.pull.duration=max(1,duration)
 M.session.duration=M.session.duration+M.pull.duration
 M.fighting=false
 M.Changed()
end

local function start(now)
 local pull=segment(M.session.name)
 M.pull=pull
 M.session.pull=pull
 M.started,M.lastHostile,M.lastAction=now,now,now
 M.combatSeen=nil
 M.fighting=true
 M.Changed()
end

local function higherSpell(a,b)
 return a.total>b.total or a.total==b.total and a.id<b.id
end
local combinedSpellCache=setmetatable({},{__mode='k'})
local function spellInputs(actor,key,out)
 if not actor.parts then return actor[key]end
 local cache=combinedSpellCache[out]or {byID={},pool={}}
 combinedSpellCache[out]=cache
 wipe(cache.byID)
 local count=0
 for _,part in ipairs(actor.parts)do
  for _,spell in pairs(part[key]or {})do
   local sum=cache.byID[spell.id]
   if not sum then
    count=count+1
    sum=cache.pool[count]or {}
    cache.pool[count]=sum
    sum.id,sum.name,sum.total=spell.id,spell.name,0
    cache.byID[spell.id]=sum
   end
   sum.total=sum.total+spell.total
  end
 end
 return cache.byID
end

function M.RankSpells(actor,kind,out,all)
 out=out or {}
 for i=#out,1,-1 do out[i]=nil end
 local spells=spellInputs(actor,kind=='damage'and 'damageSpells'or 'healingSpells',out)
 for _,spell in pairs(spells or {})do
  if all then out[#out+1]=spell
  else
   local i=#out
   while i>0 and higherSpell(spell,out[i])do i=i-1 end
   if i<5 then
    table.insert(out,i+1,spell)
    out[6]=nil
   end
  end
 end
 if all then table.sort(out,higherSpell)end
 return out
end

local function compactSpells(actor,kind)
 local result={}
 for _,spell in ipairs(M.RankSpells(actor,kind))do
  result[spell.id]={id=spell.id,name=spell.name,total=spell.total}
 end
 return result
end

function M.Archive(session)
 if not session or session.damage<=0 and session.healing<=0 then return end
 local history=M.history
 local snapshot=segment(session.name)
 snapshot.date=date('%Y-%m-%d %H:%M')
 snapshot.damage,snapshot.healing,snapshot.duration=session.damage,session.healing,session.duration
 for guid,actor in pairs(session.actors)do
  snapshot.actors[guid]={guid=guid,name=actor.name,class=actor.class,className=actor.className,role=actor.role,damage=actor.damage,
   healing=actor.healing,overkill=actor.overkill,overheal=actor.overheal,petDamage=actor.petDamage,
   peakDamage=actor.peakDamage,peakHealing=actor.peakHealing,specName=actor.specName,specIcon=actor.specIcon,
   petHealing=actor.petHealing,damageSpells=compactSpells(actor,'damage'),healingSpells=compactSpells(actor,'healing')}
 end
 table.insert(history,1,snapshot)
 history[L.historyLimit+1]=nil
end

local metrics={'damage','healing','overkill','overheal','petDamage','petHealing'}
local function mergeSession(total,source)
 if not source then return end
 total.damage=total.damage+source.damage
 total.healing=total.healing+source.healing
 total.duration=total.duration+source.duration
 for guid,actor in pairs(source.actors)do
  local entry=total.actors[guid]or {guid=guid,parts={}}
  total.actors[guid]=entry
  if entry.revision~=M.revision then
   entry.revision=M.revision
   for _,key in ipairs(metrics)do entry[key]=0 end
   entry.peakDamage,entry.peakHealing,entry.specName,entry.specIcon=nil,nil,nil,nil
   wipe(entry.parts)
  end
  entry.name,entry.class,entry.className,entry.role=actor.name,actor.class,actor.className,actor.role
  if actor.specName then entry.specName,entry.specIcon=actor.specName,actor.specIcon end
  for _,key in ipairs(metrics)do entry[key]=entry[key]+(actor[key]or 0)end
  local hit,heal=actor.peakDamage,actor.peakHealing
  if hit and higherPeak(entry.peakDamage,hit.total,hit.critical)then entry.peakDamage=hit end
  if heal and (not entry.peakHealing or heal.total>entry.peakHealing.total)then entry.peakHealing=heal end
  entry.parts[#entry.parts+1]=actor
 end
end

-- Keep recent snapshots small. The combined view is computed only when displayed.
function M.GetTotal()
 local total=M.aggregate or segment('All sessions')
 M.aggregate=total
 if total.revision==M.revision then return total end
 total.damage,total.healing,total.duration=0,0,0
 for i=#M.history,1,-1 do mergeSession(total,M.history[i])end
 mergeSession(total,M.outdoor)
 mergeSession(total,M.instance)
 for guid,entry in pairs(total.actors)do
  if entry.revision~=M.revision then total.actors[guid]=nil end
 end
 total.revision=M.revision
 return total
end

-- The original client exposes the dungeon map/type/difficulty, which can be shared by
-- several copies. Re-entry to that map is ambiguous and keeps the previous run.
function M.SelectSession(instanceKey,instanceName,autoSession,now)
 local target
 if instanceKey then
  if not M.instance or autoSession and M.instanceKey~=instanceKey then
   if M.session==M.instance then M.EndPull(now)end
   M.Archive(M.instance)
   M.instance=segment(instanceName)
  elseif M.instanceKey~=instanceKey then
   M.instance.name='Instances'
  end
  M.instanceKey=instanceKey
  target=M.instance
 else
  M.outdoor=M.outdoor or segment('Open world')
  target=M.outdoor
 end
 if target==M.session then return end
 M.EndPull(now)
 M.session,M.pull=target,target.pull
 M.Changed()
end

function M.Reset(now)
 if not M.session then return end
 M.EndPull(now)
 M.Archive(M.session)
 local fresh=segment(M.session==M.instance and (M.instanceName or M.session.name)or M.session.name)
 if M.session==M.instance then M.instance=fresh else M.outdoor=fresh end
 M.session,M.pull=fresh,nil
 M.Changed()
end

function M.CombatLog(_,event,source,sourceName,sourceFlags,dest,destName,destFlags,...)
 local damage,heal=damageEvents[event],healEvents[event]
 local missed=missEvents[event]
 local hostile=damage or missed
 if not hostile and not heal and event~='SPELL_SUMMON'then return end
 if not source or not dest then return end
 local owner=M.Resolve(source)
 if event=='SPELL_SUMMON'then
  if owner and has(destFlags,petFlags)then summon(dest,owner.guid,GetTime())end
  return
 end
 if not M.session then return end
 local target=M.Resolve(dest)
 if hostile then
  if owner then
   if target or has(destFlags,friendlyFlag)then return end
  elseif not target or has(sourceFlags,friendlyFlag)then return end
 elseif not owner or not M.fighting then return end

 local spell,name,amount,extra
 if not missed then
  if event=='SWING_DAMAGE'then
   spell=0;amount,extra=...
  else
   local school
   spell,name,school,amount,extra=...
  end
  if type(amount)~='number'or amount<=0 then return end
 end
 local now=GetTime()
 if hostile then
  if not M.fighting then start(now)end
  M.lastHostile=now
 end
 if not owner or missed then return end
 M.lastAction=now
 extra=min(amount,max(0,tonumber(extra)or 0))
 local kind=damage and 'damage'or 'healing'
 local critical
 if damage then
  local flag=select(event=='SWING_DAMAGE'and 7 or 10,...)
  if flag==true or flag==1 then critical=true end
 end
 add(M.pull,owner,kind,spell or OTHER,name,amount-extra,extra,source~=owner.guid,critical)
 add(M.session,owner,kind,spell or OTHER,name,amount-extra,extra,source~=owner.guid,critical)
 M.Changed()
end
