-- Wrath combat log accounting. Totals are independent of formatting and the window.
local E=EpochModsStormscion
local L=E.CombatMeterLoader
local M={roster={},pets={},guardians={},units={},revision=0,defensiveRevision=0,raidRevision=0,interruptRevision=0}
E.CombatMeter=M
local max, min=math.max,math.min
local MAX_ACTORS,MAX_SPELLS,MAX_SUMMONS=80,96,96
local DEATH_LIMIT,EVENT_LIMIT,RECAP_SECONDS=8,20,12
local INCOMING_LIMIT,TIMELINE_LIMIT=32,24
local INTERRUPT_USE_LIMIT,INTERRUPT_LINK_SECONDS=12,.6
local OTHER=-1
local damageEvents={SWING_DAMAGE=true,RANGE_DAMAGE=true,SPELL_DAMAGE=true,
 SPELL_PERIODIC_DAMAGE=true,DAMAGE_SHIELD=true}
local missEvents={SWING_MISSED=true,RANGE_MISSED=true,SPELL_MISSED=true,
 SPELL_PERIODIC_MISSED=true,DAMAGE_SHIELD_MISSED=true}
local healEvents={SPELL_HEAL=true,SPELL_PERIODIC_HEAL=true}
local friendlyFlag=COMBATLOG_OBJECT_REACTION_FRIENDLY or 16
local hostileFlag=COMBATLOG_OBJECT_REACTION_HOSTILE or 64
local petFlags=(COMBATLOG_OBJECT_TYPE_PET or 4096)+(COMBATLOG_OBJECT_TYPE_GUARDIAN or 8192)
local band=bit and bit.band
local function has(flags,mask)return band and type(flags)=='number'and band(flags,mask)~=0 end

-- Reference cooldowns in seconds. An observed use says nothing about a talent,
-- glyph, reset, or another use that happened outside the local combat log.
local defensives={
 [33206]={'PRIEST',180,'external','Pain Suppression'},[47788]={'PRIEST',180,'external','Guardian Spirit'},
 [6940]={'PALADIN',120,'external','Hand of Sacrifice'},[1022]={'PALADIN',300,'external','Hand of Protection'},
 [31821]={'PALADIN',120,'group','Aura Mastery'},[64205]={'PALADIN',120,'group','Divine Sacrifice'},
 [871]={'WARRIOR',300,'personal','Shield Wall'},[12975]={'WARRIOR',180,'personal','Last Stand'},
 [22812]={'DRUID',60,'personal','Barkskin'},[61336]={'DRUID',180,'personal','Survival Instincts'},
 [498]={'PALADIN',180,'personal','Divine Protection'},[642]={'PALADIN',300,'personal','Divine Shield'},
 [47585]={'PRIEST',120,'personal','Dispersion'},[5277]={'ROGUE',180,'personal','Evasion'},
 [31224]={'ROGUE',90,'personal','Cloak of Shadows'},[45438]={'MAGE',300,'personal','Ice Block'},
 [48792]={'DEATHKNIGHT',120,'personal','Icebound Fortitude'},[48707]={'DEATHKNIGHT',45,'personal','Anti-Magic Shell'},
 [55233]={'DEATHKNIGHT',60,'personal','Vampiric Blood'},[19263]={'HUNTER',90,'personal','Deterrence'},
 [30823]={'SHAMAN',60,'personal','Shamanistic Rage'},
}
local defensiveRanks={[5599]=1022,[10278]=1022,[26669]=5277}
-- Reborn Kick ranks observed in ZF. The base times match the existing cooldown reference.
-- Spell Lock observations exercise pet ownership. Its timer remains unknown.
local interruptFamily={[1767]=1766,[1769]=1766,[2139]=2139,[19647]=19647}
local interruptBase={[1766]=10,[2139]=24}

function M.InterruptsChanged()
 M.interruptRevision=M.interruptRevision+1
 if M.Wake then M.Wake()end
end

function M.SetInterruptTracking(enabled)
 enabled=enabled and true or nil
 if M.interruptTracking==enabled then return end
 M.interruptTracking=enabled
 if not enabled then
  for _,owner in pairs(M.roster)do owner.interruptUses=nil end
 end
 M.InterruptsChanged()
end

function M.ForgetInterruptCaster(owner,caster)
 local uses=owner.interruptUses
 if not uses then return end
 local retained={next=1}
 for i=#uses,1,-1 do
  local use=uses[(uses.next-i-1)%#uses+1]
  if use.caster~=caster then retained[#retained+1]=use end
 end
 retained.next=#retained%INTERRUPT_USE_LIMIT+1
 owner.interruptUses=#retained>0 and retained or nil
end

local function observeInterrupt(owner,caster,pet,target,id,name,now,stamp,evidence,detail,stoppedID)
 local family=interruptFamily[id]
 if not family and evidence~='success'then return end
 family=family or id
 stamp=type(stamp)=='number'and stamp or now
 local uses=owner.interruptUses
 if not uses then uses={next=1};owner.interruptUses=uses end
 local use
 for i=1,#uses do
  local recent=uses[(uses.next-i-1)%#uses+1]
  if now-recent.at<=INTERRUPT_LINK_SECONDS and math.abs(stamp-recent.firstStamp)<=INTERRUPT_LINK_SECONDS
   and recent.caster==caster and recent.family==family
   and (not recent.target or not target or recent.target==target)then
   if recent[evidence] then
    if recent[evidence]==detail and recent[evidence..'Stamp']==stamp
     and (evidence~='success'or recent.stoppedID==stoppedID)then return true end
   elseif not (evidence=='success'and recent.miss or evidence=='miss'and recent.success)then
    use=recent;break
   end
  end
 end
 if not use then
  use={id=id,family=family,name=name,caster=caster,pet=pet,at=now,firstStamp=stamp}
  uses[uses.next]=use
  uses.next=uses.next%INTERRUPT_USE_LIMIT+1
 end
 use.target=target or use.target
 use[evidence],use[evidence..'Stamp']=detail,stamp
 if evidence=='success'then use.stoppedID=stoppedID end
 if evidence~='success'then
  use.base=interruptBase[family]
  if use.base then use.expires=use.at+use.base end
 end
 M.InterruptsChanged()
end

local function segment(name)
 return {name=name,actors={},damage=0,healing=0,interrupts=0,deaths={},deathCount=0,duration=0,count=0}
end

local function timeline(kind,now,entry)
 local analysis=M.pull.analysis
 local ring=analysis.timeline[kind]
 if not ring then ring={next=1,count=0};analysis.timeline[kind]=ring end
 analysis.sequence=analysis.sequence+1
 entry.elapsed,entry.sequence,entry.kind=now-M.started,analysis.sequence,kind
 ring[ring.next]=entry
 ring.next=ring.next%TIMELINE_LIMIT+1
 ring.count=ring.count+1
 if entry.stolen and ring.stolenCount then ring.stolenCount=ring.stolenCount+1 end
end

function M.DefensivesChanged()
 M.defensiveRevision=M.defensiveRevision+1
 if M.Wake then M.Wake()end
end

local function observeDefensive(event,source,dest,id,name,auraType)
 id=defensiveRanks[id]or id
 local spell=defensives[id]
 local owner=M.roster[source]
 if not spell or not owner or owner.class~=spell[1]then return end
 local cast=event=='SPELL_CAST_SUCCESS'
 local target=M.roster[dest]
 if not cast and (auraType~='BUFF'or spell[3]=='group' or not target
   or spell[3]=='personal'and source~=dest)then return end
 local now=GetTime()
 local targetName=spell[3]=='personal'and owner.name or spell[3]=='external'and target and target.name or nil
 local records=owner.defensives
 if not records then records={};owner.defensives=records end
 local record=records[id]
 if record then
  local age=now-record.at
  local alreadySeen=cast and record.cast or not cast and record.aura
  if age<=.25 or age<=2 and not alreadySeen then
   if cast then record.cast=true else record.aura=true end
   if targetName and not record.target then
    record.target=targetName
    if M.fighting and record.pullNumber==M.pullNumber then
     record.entry.target=targetName
     M.Changed()
    end
    M.DefensivesChanged()
   end
   return
  end
 end
 record={id=id,guid=source,name=name or spell[4],at=now,expires=now+spell[2],base=spell[2],
  category=spell[3],target=targetName,cast=cast,aura=not cast}
 records[id]=record
 if M.fighting then
  local entry={id=id,name=name or spell[4],source=owner.name,target=targetName,category=spell[3]}
  record.entry,record.pullNumber=entry,M.pullNumber
  timeline('defensive',now,entry)
  M.lastAction=now
  M.Changed()
 end
 M.DefensivesChanged()
end

local function incoming(member,source,id,name,amount,absorbed,fullAbsorb,now)
 local summary=M.pull.analysis.incoming
 local key=id or name or OTHER
 local row=summary.spells[key]
 if not row then
  if summary.count>=INCOMING_LIMIT then key=OTHER
  else summary.count=summary.count+1 end
  row=summary.spells[key]or {id=key==OTHER and OTHER or id,name=key~=OTHER and name or nil,
   total=0,hits=0,absorbed=0,unknownAbsorbs=0}
  summary.spells[key]=row
 end
 local player=summary.players[member.guid]
 if not player then
  local guid,caption,class=member.guid,member.name,member.class
  if summary.playerCount>=MAX_ACTORS then guid,caption,class=OTHER,'Other players',nil
  else summary.playerCount=summary.playerCount+1 end
  player=summary.players[guid]or {guid=guid,name=caption,class=class,total=0,hits=0,absorbed=0,unknownAbsorbs=0}
  summary.players[guid]=player
 end
 summary.total=summary.total+amount
 summary.absorbed=summary.absorbed+absorbed
 row.total=row.total+amount
 row.absorbed=row.absorbed+absorbed
 player.total=player.total+amount
 player.absorbed=player.absorbed+absorbed
 if fullAbsorb then
  if absorbed==0 then
   summary.unknownAbsorbs=summary.unknownAbsorbs+1
   row.unknownAbsorbs=row.unknownAbsorbs+1
   player.unknownAbsorbs=player.unknownAbsorbs+1
  end
 else
  row.hits=row.hits+1
  player.hits=player.hits+1
  if not row.peak or amount>row.peak then row.peak,row.victim=amount,member.name end
  if not player.peak or amount>player.peak then
   player.peak,player.spellID,player.spellName,player.source=amount,id,name,source
  end
  if amount>0 and (not summary.peak or amount>summary.peak.total)then
   local peak=summary.peak or {};summary.peak=peak
   peak.total,peak.elapsed,peak.id,peak.name=amount,now-M.started,id,name
   peak.source,peak.target=source,member.name
  end
 end
end

function M.LoadHistory(saved)
 local history=type(saved)=='table'and saved or {}
 local encounters=type(history.encounters)=='table'and history.encounters or {}
 for i=#history,L.historyLimit+1,-1 do history[i]=nil end
 for i=#encounters,L.encounterLimit+1,-1 do encounters[i]=nil end
 history.encounters=encounters
 M.history,M.encounters=history,encounters
 return history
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

local function actorFor(seg,owner)
 local guid=owner.guid
 local actor=seg.actors[guid]
 if not actor then
  if seg.count>=MAX_ACTORS then return end
  seg.count=seg.count+1
  actor={guid=guid,name=owner.name,class=owner.class,className=owner.className,role=owner.role,damage=0,healing=0,
   interrupts=0,petInterrupts=0,interruptSpells={},interruptCount=0,
   overkill=0,overheal=0,petDamage=0,petHealing=0,damageSpells={},healingSpells={},damageCount=0,healCount=0}
  seg.actors[guid]=actor
 end
 return actor
end

local function add(seg,owner,kind,spell,name,value,extra,isPet,critical)
 seg[kind]=seg[kind]+value
 local actor=actorFor(seg,owner)
 if not actor then return end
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

local function addInterrupt(seg,owner,isPet,id,name,stoppedID,stoppedName)
 seg.interrupts=seg.interrupts+1
 local actor=actorFor(seg,owner)
 if not actor then return end
 actor.interrupts=actor.interrupts+1
 if isPet then actor.petInterrupts=actor.petInterrupts+1 end
 local spells=actor.interruptSpells
 local key=id..':'..(stoppedID or 0)
 local row=spells[key]
 if not row then
  if actor.interruptCount>=MAX_SPELLS then key,id,name,stoppedID,stoppedName=OTHER,OTHER,nil,nil,nil
  else actor.interruptCount=actor.interruptCount+1 end
  row=spells[key]or {id=id,name=name,stoppedID=stoppedID,stoppedName=stoppedName,total=0}
  spells[key]=row
 end
 row.total=row.total+1
end

function M.FightTime(now)
 if not M.pull then return 0 end
 if M.fighting then return max(0,now-M.started)end
 return M.pull.duration
end

local function latestMoment(timeline,kind)
 local ring=timeline and timeline[kind]
 if ring and #ring>0 then
  local nextIndex=ring.next or #ring+1
  return ring[(nextIndex-2)%#ring+1]
 end
end

-- Non-owning view of one pull. Nil counters mean the saved data lacks that metric.
function M.GetPullReview(pull,now)
 if type(pull)~='table'or pull~=M.pull and not pull.encounter then return end
 local active=pull==M.pull and M.fighting
 local analysis=pull.analysis
 local events=analysis and analysis.timeline
 local dispels=events and events.dispel
 local defensives=events and events.defensive
 return {name=pull.name,instance=pull.instance,date=pull.date,result=pull.result,
  active=not not active,duration=active and M.FightTime(now or GetTime())or pull.duration,
  deathCount=pull.deathCount,deaths=pull.deaths,interruptCount=pull.interrupts,
  dispelCount=dispels and dispels.count,stealCount=dispels and dispels.stolenCount,
  defensiveCount=defensives and defensives.count,
  interrupt=latestMoment(events,'interrupt'),dispel=latestMoment(events,'dispel'),
  defensive=latestMoment(events,'defensive'),incoming=analysis and analysis.incoming,healing=analysis and analysis.healing}
end

local snapshot
local pullSnapshots=setmetatable({},{__mode='kv'})
function M.GetPullSnapshot(pull)return pullSnapshots[pull]end

function M.EndPull(now,result)
 if not M.fighting then return end
 local pull=M.pull
 local finish=result and now or min(now,max(M.lastHostile,M.lastAction,M.combatSeen or 0))
 pull.duration=max(1,finish-M.started)
 M.session.duration=M.session.duration+pull.duration
 M.fighting=false
 M.recent=nil
 if pull.encounterID then pull.result=result or 'Incomplete' end
 local saved=snapshot(pull,12)
 saved.encounter=true
 pull.date=saved.date
 pullSnapshots[pull]=saved
 table.insert(M.encounters,1,saved)
 M.encounters[L.encounterLimit+1]=nil
 M.Changed()
end

local function start(now,id,name)
 local location=M.instanceName or M.session.name
 local pull=segment(name or location)
 pull.encounterID,pull.instance=id,location
 pull.analysis={incoming={total=0,absorbed=0,unknownAbsorbs=0,count=0,spells={},playerCount=0,players={}},
  healing={effective=0,overheal=0,unknown=0,events=0},
  timeline={dispel={count=0,next=1,stolenCount=0},defensive={count=0,next=1}},sequence=0}
 M.pull=pull
 M.pullNumber=(M.pullNumber or 0)+1
 M.session.pull=pull
 M.recent={}
 M.started,M.lastHostile,M.lastAction=now,now,now
 M.combatSeen=nil
 M.fighting=true
 M.Changed()
end

function M.StartEncounter(now,id,name)
 if not M.session or type(id)~='number'or type(name)~='string'or name==''then return end
 if M.fighting and M.pull.encounterID==id then return end
 M.EndPull(now)
 start(now,id,name)
end

function M.FinishEncounter(now,id,success)
 if not M.fighting or M.pull.encounterID~=id or not M.pull.encounterID then return end
 local result
 if success==1 or success==true then result='Defeated'
 elseif success==0 or success==false then result='Wipe'
 else result='Incomplete' end
 M.EndPull(now,result)
end

local spellKeys={damage='damageSpells',healing='healingSpells',interrupts='interruptSpells'}
local function higherSpell(a,b)
 if a.total~=b.total then return a.total>b.total end
 if a.id~=b.id then return a.id<b.id end
 return (a.stoppedID or 0)<(b.stoppedID or 0)
end
local combinedSpellCache=setmetatable({},{__mode='k'})
local function spellInputs(actor,key,out)
 if not actor.parts then return actor[key]end
 local cache=combinedSpellCache[out]or {byID={},pool={}}
 combinedSpellCache[out]=cache
 wipe(cache.byID)
 local count=0
 for _,part in ipairs(actor.parts)do
  for id,spell in pairs(part[key]or {})do
   local sum=cache.byID[id]
   if not sum then
    count=count+1
    sum=cache.pool[count]or {}
    cache.pool[count]=sum
    sum.id,sum.name,sum.total=spell.id,spell.name,0
    sum.stoppedID,sum.stoppedName=spell.stoppedID,spell.stoppedName
    cache.byID[id]=sum
   end
   sum.total=sum.total+spell.total
  end
 end
 return cache.byID
end

function M.RankSpells(actor,kind,out,all)
 out=out or {}
 for i=#out,1,-1 do out[i]=nil end
 local spells=spellInputs(actor,spellKeys[kind],out)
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

local function compactSpells(actor,kind,limit)
 local result={}
 for i,spell in ipairs(M.RankSpells(actor,kind,nil,limit>5))do
  if i>limit then break end
  local key=spell.id
  if kind=='interrupts'and key~=OTHER then key=key..':'..(spell.stoppedID or 0)end
  result[key]={id=spell.id,name=spell.name,total=spell.total,stoppedID=spell.stoppedID,stoppedName=spell.stoppedName}
 end
 return result
end

snapshot=function(session,limit)
 local saved=segment(session.name)
 saved.date=date('%Y-%m-%d %H:%M')
 saved.encounterID,saved.instance,saved.result=session.encounterID,session.instance,session.result
 saved.damage,saved.healing,saved.interrupts,saved.duration=session.damage,session.healing,session.interrupts,session.duration
 saved.deathCount,saved.analysis=session.deathCount,session.analysis
 -- Recaps and peak records from finalized segments are immutable.
 for i,death in ipairs(session.deaths)do saved.deaths[i]=death end
 for guid,actor in pairs(session.actors)do
  saved.actors[guid]={guid=guid,name=actor.name,class=actor.class,className=actor.className,role=actor.role,damage=actor.damage,
   healing=actor.healing,overkill=actor.overkill,overheal=actor.overheal,petDamage=actor.petDamage,
   interrupts=actor.interrupts,petInterrupts=actor.petInterrupts,interruptSpells=compactSpells(actor,'interrupts',limit),
   peakDamage=actor.peakDamage,peakHealing=actor.peakHealing,healingReview=actor.healingReview,
   specName=actor.specName,specIcon=actor.specIcon,
   petHealing=actor.petHealing,damageSpells=compactSpells(actor,'damage',limit),healingSpells=compactSpells(actor,'healing',limit)}
 end
 return saved
end

function M.Archive(session)
 if not session or session.damage<=0 and session.healing<=0 and session.interrupts<=0 and #session.deaths==0 then return end
 local saved=snapshot(session,5)
 table.insert(M.history,1,saved)
 M.history[L.historyLimit+1]=nil
end

local function addDeath(list,death)
 local i=#list
 while i>0 and list[i].when<=death.when do i=i-1 end
 if i>=DEATH_LIMIT then return end
 table.insert(list,i+1,death)
 list[DEATH_LIMIT+1]=nil
end

local metrics={'damage','healing','interrupts','overkill','overheal','petDamage','petHealing','petInterrupts'}
local function mergeSession(total,source)
 if not source then return end
 total.damage=total.damage+source.damage
 total.healing=total.healing+source.healing
 total.interrupts=total.interrupts+(source.interrupts or 0)
 if total.deathCount and source.deathCount then total.deathCount=total.deathCount+source.deathCount
 else total.deathCount=nil end
 total.duration=total.duration+source.duration
 local deaths=source.deaths
 if deaths then for i=#deaths,1,-1 do addDeath(total.deaths,deaths[i])end end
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
 total.damage,total.healing,total.interrupts,total.duration,total.deathCount=0,0,0,0,0
 wipe(total.deaths)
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
   if M.session==M.instance then M.EndPull(now)end
   M.instance.name='Instances'
   M.Changed()
  end
  M.instanceKey=instanceKey
  target=M.instance
 else
  M.outdoor=M.outdoor or segment('Open world')
  target=M.outdoor
 end
 M.instanceName=instanceName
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

local function remember(member,now,source,id,name,kind,amount,extra,absorbed,critical,periodic)
 local ring=M.recent[member.guid]
 if not ring then ring={next=1};M.recent[member.guid]=ring end
 local row=ring[ring.next]or {}
 ring[ring.next]=row
 ring.next=ring.next%EVENT_LIMIT+1
 row.at,row.source,row.id,row.name,row.kind=now,source,id,name,kind
 row.amount,row.extra,row.absorbed,row.critical,row.periodic=amount,extra,absorbed,critical,periodic
end

local function death(member,now)
 if not member or member.lastDeath and now-member.lastDeath<1 then return end
 member.lastDeath=now
 if not M.fighting then start(now)end
 local recap={name=member.name,when=time(),elapsed=now-M.started,events={},number=M.pull.deathCount+1}
 local ring=M.recent[member.guid]
 if ring then
  for i=1,#ring do
   local row=ring[(ring.next-i-1)%#ring+1]
   if now-row.at>RECAP_SECONDS then break end
   recap.events[i]={ago=now-row.at,source=row.source,id=row.id,name=row.name,kind=row.kind,amount=row.amount,
    extra=row.extra,absorbed=row.absorbed,critical=row.critical,periodic=row.periodic}
  end
  M.recent[member.guid]=nil
 end
 addDeath(M.pull.deaths,recap)
 addDeath(M.session.deaths,recap)
 M.pull.deathCount=M.pull.deathCount+1
 M.session.deathCount=M.session.deathCount+1
 timeline('death',now,{source=member.name,deathNumber=recap.number})
 M.lastAction=now
 M.Changed()
end

local environmentNames={DROWNING='Drowning',FALLING='Falling',FATIGUE='Fatigue',FIRE='Fire',LAVA='Lava',SLIME='Slime'}
local function positive(value)return type(value)=='number'and value>0 and value or 0 end
local function healingBreakdown(row,amount,extra)
 row.events=row.events+1
 if not extra or not (extra>=0 and extra<=amount)then row.unknown=row.unknown+1;return end
 row.effective=row.effective+amount-extra
 row.overheal=row.overheal+extra
end

local function combatLog(stamp,event,source,sourceName,sourceFlags,dest,destName,destFlags,...)
 if not M.session then return end
 if event=='SPELL_CAST_SUCCESS'or event=='SPELL_AURA_APPLIED'then
  local id,name,_,auraType=...
  observeDefensive(event,source,dest,id,name,auraType)
  if M.interruptTracking and event=='SPELL_CAST_SUCCESS'and interruptFamily[id]then
   local owner=M.Resolve(source)
   if owner then observeInterrupt(owner,source,source~=owner.guid and sourceName,dest,id,name,GetTime(),stamp,'cast',true)end
  end
  return
 end
 local damage,heal=damageEvents[event],healEvents[event]
 local missed=missEvents[event]
 local interrupt=event=='SPELL_INTERRUPT'
 local dispel=event=='SPELL_DISPEL'or event=='SPELL_STOLEN'
 local environmental=event=='ENVIRONMENTAL_DAMAGE'
 local instant=event=='SPELL_INSTAKILL'
 local split=event=='DAMAGE_SPLIT'
 local hostile=damage or missed
 if not dest then return end
 local member=M.roster[dest]
 if event=='UNIT_DIED'then death(member,GetTime());return end
 if not hostile and not heal and not interrupt and not dispel and not environmental and not instant and not split
  and event~='SPELL_SUMMON'then return end
 local owner=M.Resolve(source)
 if event=='SPELL_SUMMON'then
  if owner and has(destFlags,petFlags)then summon(dest,owner.guid,GetTime())end
  return
 end
 local target=M.Resolve(dest)
 local outgoing=owner and source~=dest and not target and not has(destFlags,friendlyFlag)
 if interrupt or dispel then
  local id,name=...
  local affectedID,affectedName,_,auraType=E.Client.AffectedSpell(...)
  if type(id)~='number'or id<=0 then return end
  local now=GetTime()
  if interrupt then
   if not outgoing then return end
   local pet=source~=owner.guid
   if M.interruptTracking and observeInterrupt(owner,source,pet and sourceName,dest,id,name,now,stamp,'success',true,affectedID)then return end
   if not M.fighting then start(now)end
   M.lastHostile=now
   addInterrupt(M.pull,owner,pet,id,name,affectedID,affectedName)
   addInterrupt(M.session,owner,pet,id,name,affectedID,affectedName)
   timeline('interrupt',now,{id=id,name=name,stoppedID=affectedID,stoppedName=affectedName,source=owner.name,
    pet=pet and sourceName or nil,target=destName})
  else
   if not (owner or target)or not (affectedID or affectedName)then return end
   local enemy=outgoing and has(destFlags,hostileFlag)or not owner and target and has(sourceFlags,hostileFlag)
   if not M.fighting then
    if not enemy then return end
    start(now)
   end
   if enemy then M.lastHostile=now end
   timeline('dispel',now,{id=id,name=name,removedID=affectedID,removedName=affectedName,auraType=auraType,
    source=owner and owner.name or sourceName,sourceGUID=source,target=destName or target and target.name,targetGUID=dest,
    pet=owner and source~=owner.guid and sourceName or nil,stolen=event=='SPELL_STOLEN'})
  end
  M.lastAction=now
  M.Changed()
  return
 end
 local hostileAction=hostile and (outgoing or source and not owner and target and not has(sourceFlags,friendlyFlag))
 if not hostileAction and not (member and (M.fighting or environmental or instant))and not (heal and owner and M.fighting)then return end
 local sourceLabel=sourceName or (owner and owner.name)
 local spell,name,offset
 if event=='SWING_DAMAGE'or event=='SWING_MISSED'then spell,offset=0,1
 elseif environmental then name=environmentNames[(...)]or (...)or 'Environment';offset=2
 else spell,name=...;offset=4 end
 local now=GetTime()
 if instant then
  if not M.fighting then start(now)end
  remember(member,now,sourceLabel,spell,name,'instant',0,0,0)
  return
 end
 if missed then
  if hostileAction then
   if not M.fighting then start(now)end
   M.lastHostile=now
  end
  local miss,first,second=select(offset,...)
  if M.interruptTracking and owner and event=='SPELL_MISSED'and interruptFamily[spell]and type(miss)=='string'then
   observeInterrupt(owner,source,source~=owner.guid and sourceName,dest,spell,name,now,stamp,'miss',miss)
  end
  if member and M.fighting and miss=='ABSORB'then
   local absorbed=positive(second)>0 and second or positive(first)
   remember(member,now,sourceLabel,spell,name,'absorb',absorbed,0,0)
   incoming(member,sourceLabel,spell,name,0,absorbed,true,now)
   M.lastAction=now
   M.Changed()
  end
  return
 end
 local amount,extra=select(offset,...)
 if positive(amount)==0 then return end
 if hostileAction or environmental then
  if not M.fighting then start(now)end
  M.lastHostile=now
 end
 local loggedExtra=tonumber(extra)
 extra=min(amount,positive(loggedExtra))
 local auxiliary=select(offset+(heal and 2 or 5),...)
 local flag=select(offset+(heal and 3 or 6),...)
 local critical=flag==true or flag==1
 if member then
  local periodic=event=='SPELL_PERIODIC_DAMAGE'or event=='SPELL_PERIODIC_HEAL'
  remember(member,now,sourceLabel,spell,name,heal and 'heal'or 'damage',amount-extra,extra,positive(auxiliary),critical,periodic)
  if not heal then
   incoming(member,sourceLabel,spell,name,amount-extra,positive(auxiliary),false,now)
   M.lastAction=now
  end
 end
 if not (damage and outgoing or heal and owner)then
  if member and not heal then M.Changed()end
  return
 end
 M.lastAction=now
 local kind=damage and 'damage'or 'healing'
 add(M.pull,owner,kind,spell or OTHER,name,amount-extra,extra,source~=owner.guid,critical)
 add(M.session,owner,kind,spell or OTHER,name,amount-extra,extra,source~=owner.guid,critical)
 if heal then
  local summary=M.pull.analysis.healing
  healingBreakdown(summary,amount,loggedExtra)
  local actor=M.pull.actors[owner.guid]
  if actor then
   actor.healingReview=actor.healingReview or {effective=0,overheal=0,unknown=0,events=0}
   healingBreakdown(actor.healingReview,amount,loggedExtra)
  end
 end
 M.Changed()
end

function M.CombatLog(stamp,event,source,...)
 if type(source)=='boolean'then
  local src,name,flags,_,dst,dname,dflags=...
  combatLog(stamp,event,src,name,flags,dst,dname,dflags,select(9,...))
 else combatLog(stamp,event,source,...)end
end
