-- Use installed providers when available. On stock Wrath, estimate observed
-- healing and share targeted cast estimates with Storm UI group members.
do
local E=EpochModsStormscion
local B={ALL_HEALS=23,HOT_HEALS=4}
E.HealPredictionBackend=B
local events={
 'HealComm_HealStarted','HealComm_HealStopped','HealComm_HealDelayed',
 'HealComm_HealUpdated','HealComm_ModifierChanged','HealComm_GUIDDisappeared',
}
local rosterEvents={
 'PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','UNIT_TARGET',
 'RAID_ROSTER_UPDATE','PARTY_MEMBERS_CHANGED','UNIT_PET','UPDATE_MOUSEOVER_UNIT',
}
local localEvents={
 'UNIT_SPELLCAST_SENT','UNIT_SPELLCAST_START','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_STOP',
 'UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_FAILED','UNIT_SPELLCAST_INTERRUPTED',
 'COMBAT_LOG_EVENT_UNFILTERED','UNIT_AURA',
}
local listeners,units,names={},{},{}
local groupTargets,groupCasters,groupNames={},{},{}
local directSamples,hotSamples,hotTargets,peerCasts,peerTargets,peerHistory={},{},{},{},{},{}
local sampleCounts,watchers={},0
local frame,mode,external,cast,sent,channel,transport,spellTooltip
local prefix='StormUIHeal1'
local castSequence=0
local localUnits={'target','targettarget','focus','focustarget','mouseover'}
local function wipeTable(values)for key in pairs(values)do values[key]=nil end end
local function nonnegative(value)
 return type(value)=='number'and value==value and value>0 and value<math.huge and value or 0
end
local function canAssist(unit)
 if not UnitCanAssist then return true end
 local friendly=UnitCanAssist('player',unit)
 return friendly==true or friendly==1
end
local function nameset(index,name,guid)
 local known=index[name]
 if known==nil then index[name]=guid elseif known~=guid then index[name]=false end
end
local function remember(unit,group,caster)
 local guid=UnitGUID(unit)
 if not guid then return end
 units[guid]=units[guid]or unit
 if group then groupTargets[guid]=true end
 if caster then groupCasters[guid]=true end
 if not UnitName then return end
 local name,realm=UnitName(unit)
 if name and name~=''then
  local short=name:lower()
  local full=realm and realm~=''and (name..'-'..realm:gsub('%s','')):lower()
  nameset(names,short,guid)
  if full then nameset(names,full,guid)end
  if caster then
   nameset(groupNames,short,guid)
   if not full and GetRealmName then
    local current=GetRealmName()
    if current and current~=''then full=(name..'-'..current:gsub('%s','')):lower()end
   end
   if full then nameset(groupNames,full,guid)end
  end
 end
end
local function roster()
 wipeTable(units);wipeTable(names)
 wipeTable(groupTargets);wipeTable(groupCasters);wipeTable(groupNames)
 remember('player',true,true);remember('pet',true)
 for _,unit in ipairs(localUnits)do remember(unit)end
 local raid=math.min(40,GetNumRaidMembers and GetNumRaidMembers()or 0)
 local party=math.min(4,GetNumPartyMembers and GetNumPartyMembers()or 0)
 local unitPrefix=raid>0 and 'raid'or 'party'
 channel=raid>0 and 'RAID'or party>0 and 'PARTY'or nil
 for index=1,raid>0 and raid or party do
  remember(unitPrefix..index,true,true)
  remember(unitPrefix..'pet'..index,true)
 end
end
local function unitFor(guid)
 if not guid then return end
 local unit=units[guid]
 if not unit or UnitGUID(unit)~=guid then roster();unit=units[guid]end
 return unit
end
local function notify(event,...)
 local set=listeners[event]
 if not set then return end
 for owner,fn in pairs(set)do fn(owner,event,...)end
end
local function updateGuid(guid)
 if guid then notify('HealComm_ModifierChanged',guid)end
end
local function notifyCast(event,record,caster)
 if record then notify(event,caster or UnitGUID('player'),record.id or 0,1,record.ends,record.guid)end
end
local function removePeer(caster)
 local previous=peerCasts[caster]
 if not previous then return end
 peerCasts[caster]=nil
 local targets=peerTargets[previous.guid]
 targets[caster]=nil
 if not next(targets)then peerTargets[previous.guid]=nil end
 return previous
end
local function sendCast(record,stop)
 if not transport or not record or not record.sequence or not channel then return end
 local message
 if stop then message='0:'..record.sequence
 elseif groupTargets[record.guid]and record.amount<=1000000 then
  local milliseconds=math.floor((record.ends-GetTime())*1000+.5)
  if milliseconds<1 or milliseconds>15000 then return end
  message=('1:%d:%s:%d:%d:%d'):format(record.sequence,record.guid,record.id or 0,record.amount,milliseconds)
 else return end
 pcall(transport,prefix,message,channel)
end
local function clearCast()
 local previous=cast
 cast=nil;sent=nil
 sendCast(previous,true)
 notifyCast('HealComm_HealStopped',previous)
end
local function key(name,rank)return name and name..'\1'..(rank or '')end
-- Use the client spellbook for the cast's exact rank and its server's numbers.
-- Only read direct-heal descriptions, so a periodic amount cannot seed a cast.
local directHealFamilies={5185,8936,50464,2050,2054,2060,2061,635,19750,331,8004}
B.DirectHealFamilies=directHealFamilies
local function tooltipHealAmount(text)
 local roll=text and (text:match('Heals a friendly target for (.+)')or text:match('Heal your target for (.+)')
  or text:match('heals a single target for (.+)'))
 if not roll then return end
 local minimum,rest=roll:match('^([%d,]+)%s*(.*)')
 if not minimum then return end
 local maximum=rest:match('^to%s+([%d,]+)')or rest:match('^%-%s*([%d,]+)')or rest:match('^–%s*([%d,]+)')
 minimum=tonumber((minimum:gsub(',','')))
 if not minimum or minimum<=0 then return end
 maximum=maximum and tonumber((maximum:gsub(',','')))or minimum
 return math.floor((minimum+math.max(minimum,maximum))/2+.5)
end
local function estimateDirect(name,rank,id)
 local supported
 for _,familyID in ipairs(directHealFamilies)do
  if GetSpellInfo(familyID)==name then supported=true;break end
 end
 if not supported then return end
 local rules=E.SpellRules
 local known=rules and rules.Spellbook()[name]
 local slot=known and known.ranks[rank or '']
 if not slot and not id then return end
 spellTooltip=spellTooltip or CreateFrame('GameTooltip','StormUIHealingSpellTooltip',UIParent,'GameTooltipTemplate')
 local tip=spellTooltip
 local book=BOOKTYPE_SPELL or 'spell'
 tip:SetOwner(UIParent,'ANCHOR_NONE');tip:ClearLines()
 local ok
 if slot and tip.SetSpell then
  ok=pcall(tip.SetSpell,tip,slot,book)
  if not id and GetSpellLink then
   local link=GetSpellLink(slot,book)
   id=link and tonumber(link:match('spell:(%d+)'))
  end
 end
 if not ok and id and tip.SetHyperlink then
  tip:ClearLines()
  ok=pcall(tip.SetHyperlink,tip,'spell:'..id)
 end
 local amount
 if ok then
  for line=2,tip:NumLines()do
   local region=_G['StormUIHealingSpellTooltipTextLeft'..line]
   amount=tooltipHealAmount(region and region:GetText())
   if amount then break end
  end
 end
 tip:Hide()
 return amount,id
end
local function sample(values,index,value)
 if values[index]==nil then
  local count=sampleCounts[values]or 0
  if count>=256 then local old=next(values);values[old]=nil
  else sampleCounts[values]=count+1 end
 end
 values[index]=value
end
local function auraEnd(unit,record,now)
 if not UnitBuff then return end
 for index=1,40 do
  local name,_,_,_,_,_,expires,caster,_,_,id=UnitBuff(unit,index)
  if not name then return end
  if (id==record.id or name==record.name)and caster and UnitGUID(caster)==record.caster then
   if type(expires)=='number'and expires>now then return expires end
   return
  end
 end
end
local function nextHot(record,now)
 local first,interval=record.nextTick,record.interval
 if not first or not interval or not record.expires then return end
 if first<=now then first=first+(math.floor((now-first)/interval)+1)*interval end
 if first<=record.expires+.05 then return first end
end
local function hotRecord(guid,caster,id,name,now)
 local target=hotTargets[guid]
 local index=caster..':'..id
 local record=target and target[index]
 if record and record.expires and record.expires>now then return record,index end
 local unit=units[guid]
 if not unit or UnitGUID(unit)~=guid then return nil,index end
 record={caster=caster,id=id,name=name}
 record.expires=auraEnd(unit,record,now)
 if not record.expires then return nil,index end
 if not target then target={};hotTargets[guid]=target end
 for otherIndex,other in pairs(target)do
  if otherIndex~=index and other.caster==caster and name and other.name==name then target[otherIndex]=nil end
 end
 target[index]=record
 return record,index
end
local function rememberPeriodic(guid,caster,id,name,amount,critical,now)
 if not guid or not caster or not groupCasters[caster]or type(id)~='number'then return end
 local record,index=hotRecord(guid,caster,id,name,now)
 if not record then return end
 local previous=hotSamples[index]
 local interval=record.lastTick and now-record.lastTick
 if not interval or interval<.4 or interval>12 then interval=previous and previous.interval end
 local tick=not critical and amount>0 and amount or record.amount or previous and previous.amount
 record.lastTick,record.amount,record.interval=now,tick,interval
 record.nextTick=interval and now+interval
 if interval and tick then sample(hotSamples,index,{interval=interval,amount=tick})end
 updateGuid(guid)
end
local function onAuraLog(event,guid,caster,id,name,now)
 if not guid or not caster or not groupCasters[caster]or type(id)~='number'then return end
 local target=hotTargets[guid]
 local index=caster..':'..id
 if event=='SPELL_AURA_REMOVED'then
  if not target or not target[index]then return end
  target[index]=nil
  if not next(target)then hotTargets[guid]=nil end
 else
  local learned=hotSamples[index]
  if not learned then return end
  if target then
   target[index]=nil
   if not next(target)then hotTargets[guid]=nil end
  end
  local record=hotRecord(guid,caster,id,name,now)
  if not record and units[guid]then
   -- The combat log can report the application before UnitBuff reflects it.
   target=hotTargets[guid]or {};hotTargets[guid]=target
   record={caster=caster,id=id,name=name,awaitAura=now+.5}
   target[index]=record
  end
  if record then
   record.amount,record.interval=learned.amount,learned.interval
   record.nextTick=now+learned.interval
  end
 end
 updateGuid(guid)
end
local function rememberHeal(...)
 local event=select(2,...)
 if event~='SPELL_HEAL'and event~='SPELL_PERIODIC_HEAL'
  and event~='SPELL_AURA_APPLIED'and event~='SPELL_AURA_REFRESH'and event~='SPELL_AURA_REMOVED'then return end
 local sourceIndex,destIndex,spellIndex=3,6,9
 if type(select(3,...))=='boolean'then
  sourceIndex=4
  if type(select(7,...))=='string'then destIndex,spellIndex=7,10
  else destIndex,spellIndex=8,12 end
 end
 local caster,guid=select(sourceIndex,...),select(destIndex,...)
 local id,name=select(spellIndex,...)
 if event~='SPELL_HEAL'and event~='SPELL_PERIODIC_HEAL'then
  return onAuraLog(event,guid,caster,id,name,GetTime())
 end
 local amount,_,_,critical=select(spellIndex+3,...)
 local landed=nonnegative(amount)
 if event=='SPELL_PERIODIC_HEAL'then
  return rememberPeriodic(guid,caster,id,name,landed,critical==true or critical==1,GetTime())
 end
 if not caster or caster~=UnitGUID('player')then return end
 if type(id)~='number'then return end
 local localized,rank=GetSpellInfo(id)
 local sampleKey=key(localized or name,rank)
 if not sampleKey then return end
 if landed>0 and critical~=true and critical~=1 then sample(directSamples,sampleKey,landed)end
 -- A landed heal should not remain a forecast if the success event is late.
 if cast and cast.key==sampleKey and cast.guid==guid then
  local pending=sent and sent.name~=cast.name and sent
  clearCast()
  sent=pending or nil
 end
end
local handlers={}
local function casting(unit,spellID)
 local name,rank,_,_,start,finish,_,_,modernID=UnitCastingInfo(unit)
 if type(finish)~='number'and type(start)=='number'then
  finish=start
  spellID=modernID or spellID
  if type(spellID)=='number'then
   local _,spellRank=GetSpellInfo(spellID)
   rank=spellRank
  else rank=nil end
 end
 return name,rank,finish,spellID
end
function handlers.UNIT_SPELLCAST_SENT(unit,name,rank,target)
 if unit~='player'then return end
 if type(target)=='number'then
  local spellName,spellRank=GetSpellInfo(target)
  name,rank,target=spellName,spellRank,name
 end
 if type(name)~='string'then return end
 roster()
 local guid=type(target)=='string'and names[target:lower()]
 if not target or target==''then
  local player,current=UnitGUID('player'),UnitGUID('target')
  local autoSelf=GetCVar and GetCVar('autoSelfCast')=='1'
  if current==player or autoSelf and (not current or not canAssist('target'))then
   guid=player
  end
 end
 local token=guid and unitFor(guid)
 if token and not canAssist(token)then guid=nil end
 if guid then sent={name=name,rank=rank,guid=guid,at=GetTime()}else sent=nil end
end
function handlers.UNIT_SPELLCAST_START(unit,_,rank,_,id)
 if unit~='player'or not UnitCastingInfo or not sent or GetTime()-sent.at>2 then return end
 if not id and type(rank)=='number'then id=rank end
 local name,castRank,finish,spellID=casting(unit,id)
 if name~=sent.name or type(finish)~='number'or finish/1000<=GetTime()then return end
 castRank=castRank and castRank~=''and castRank or sent.rank
 if type(spellID)=='number'then
  local spellName,spellRank=GetSpellInfo(spellID)
  if spellName~=name or (spellRank or '')~=(castRank or '')then spellID=nil end
 else spellID=nil end
 local sampleKey=key(name,castRank)
 local amount=sampleKey and directSamples[sampleKey]
 if not amount then amount,spellID=estimateDirect(name,castRank,spellID)end
 if not amount then return end
 local target=sent.guid
 if cast then clearCast()else sent=nil end
 castSequence=castSequence%2147483647+1
 cast={guid=target,key=sampleKey,name=name,id=spellID,ends=finish/1000,amount=amount,sequence=castSequence}
 sendCast(cast)
 notifyCast('HealComm_HealStarted',cast)
end
function handlers.UNIT_SPELLCAST_DELAYED(unit)
 if unit~='player'or not cast then return end
 local name,_,finish=casting(unit,cast.id)
 if name==cast.name and type(finish)=='number'then
  cast.ends=finish/1000
  sendCast(cast)
  notifyCast('HealComm_HealDelayed',cast)
 end
end
local function stop(unit,name,rank,_,id)
 if unit~='player'then return end
 if type(rank)=='number'then name=GetSpellInfo(rank);id=rank end
 if cast and (not name or name==cast.name or cast.id and cast.id==id)then
  local pending=sent and sent.name~=cast.name and sent
  clearCast()
  sent=pending or nil
 elseif not cast and sent and (not name or name==sent.name)then sent=nil end
end
for _,event in ipairs({'UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_SUCCEEDED','UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_FAILED'})do handlers[event]=stop end
handlers.COMBAT_LOG_EVENT_UNFILTERED=function(...)
 if select('#',...)==0 and CombatLogGetCurrentEventInfo then return rememberHeal(CombatLogGetCurrentEventInfo())end
 return rememberHeal(...)
end
function handlers.UNIT_AURA(unit)
 if not unit or not next(hotTargets)then return end
 local guid=UnitGUID(unit)
 local target=guid and hotTargets[guid]
 if not target then return end
 local now,changed=GetTime(),false
 for index,record in pairs(target)do
  local expires=auraEnd(unit,record,now)
  if expires then
   if record.expires~=expires then record.expires=expires;record.awaitAura=nil;changed=true end
  elseif not record.awaitAura or record.awaitAura<=now then target[index]=nil;changed=true end
 end
 if not next(target)then hotTargets[guid]=nil end
 if changed then updateGuid(guid)end
end
function handlers.CHAT_MSG_ADDON(tag,message,distribution,sender)
 if tag~=prefix or not channel or distribution~=channel
  or type(message)~='string'or #message>120 or type(sender)~='string'then return end
 local caster=groupNames[sender:lower()]
 if not caster or caster==UnitGUID('player')then return end
 local now=GetTime()
 local last=peerHistory[caster]
 if last and (last.channel~=channel or now-last.at>15)then last=nil end
 local stopped=tonumber(message:match('^0:(%d+)$'))
 if stopped then
  if stopped<1 or stopped>2147483647 or last and stopped<last.sequence then return end
  peerHistory[caster]={sequence=stopped,channel=channel,at=now,stopped=true}
  local previous=peerCasts[caster]
  if previous and previous.sequence<=stopped then
   removePeer(caster)
   notifyCast('HealComm_HealStopped',previous,caster)
  end
  return
 end
 local sequence,guid,id,amount,milliseconds=message:match('^1:(%d+):([%w%-]+):(%d+):(%d+):(%d+)$')
 if not sequence or not groupTargets[guid]then return end
 sequence,id,amount,milliseconds=tonumber(sequence),tonumber(id),tonumber(amount),tonumber(milliseconds)
 if sequence<1 or sequence>2147483647 or id>4294967295 or amount<1 or amount>1000000
  or milliseconds<1 or milliseconds>15000 then return end
 if last and (sequence<last.sequence or sequence==last.sequence and last.stopped)then return end
 local record={guid=guid,id=id,amount=amount,ends=now+milliseconds/1000,sequence=sequence,channel=distribution}
 local previous=removePeer(caster)
 local targets=peerTargets[guid]
 if not targets then targets={};peerTargets[guid]=targets end
 targets[caster]=record
 peerCasts[caster]=record
 peerHistory[caster]={sequence=sequence,channel=channel,at=now}
 if previous and previous.guid~=guid then notifyCast('HealComm_HealStopped',previous,caster)end
 notifyCast(previous and previous.sequence==sequence and 'HealComm_HealDelayed'or 'HealComm_HealStarted',record,caster)
end
handlers.UNIT_HEAL_PREDICTION=function(unit)
 if unit then remember(unit);updateGuid(UnitGUID(unit))end
end
local function relay(_,event,...)notify(event,...)end
local function availableLibrary()
 local source=LibStub and LibStub:GetLibrary('LibHealComm-4.0',true)
 if source and type(source.GetHealAmount)=='function'and type(source.ALL_HEALS)=='number'and type(source.HOT_HEALS)=='number'then return source end
end
local function changeBackend()
 local source=availableLibrary()
 local nextMode=source and 'external' or UnitGetIncomingHeals and 'native' or 'observed'
 if mode==nextMode and external==source then return false end
 if external and external.UnregisterAllCallbacks then external.UnregisterAllCallbacks(B)end
 external,mode=source,nextMode
 clearCast()
 transport=nil
 wipeTable(peerCasts);wipeTable(peerTargets);wipeTable(peerHistory);wipeTable(hotTargets)
 for _,event in ipairs(localEvents)do frame:UnregisterEvent(event)end
 frame:UnregisterEvent('CHAT_MSG_ADDON')
 frame:UnregisterEvent('UNIT_HEAL_PREDICTION')
 if external and external.RegisterCallback then
  for _,event in ipairs(events)do external.RegisterCallback(B,event,relay)end
 elseif nextMode=='native'then
  -- Some extended clients implement the query before the event.
  pcall(frame.RegisterEvent,frame,'UNIT_HEAL_PREDICTION')
 else
  for _,event in ipairs(localEvents)do frame:RegisterEvent(event)end
  local send=SendAddonMessage or C_ChatInfo and C_ChatInfo.SendAddonMessage
  local register=RegisterAddonMessagePrefix or C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
  local registered=true
  if register then
   local ok,result=pcall(register,prefix)
   registered=ok and result~=false and result~=0
  end
  if send and registered then
   transport=send
   frame:RegisterEvent('CHAT_MSG_ADDON')
  end
 end
 return true
end
local function invalidate()
 roster()
 local now=GetTime()
 for caster,record in pairs(peerCasts)do
  if not groupCasters[caster]or not groupTargets[record.guid]or record.channel~=channel or record.ends<=now then
   removePeer(caster);updateGuid(record.guid)
  end
 end
 for caster,last in pairs(peerHistory)do
  if not groupCasters[caster]or last.channel~=channel or now-last.at>15 then peerHistory[caster]=nil end
 end
 for guid,target in pairs(hotTargets)do
  if not units[guid]then hotTargets[guid]=nil;updateGuid(guid)
  else
   for index,record in pairs(target)do
    if not groupCasters[record.caster]or (record.expires or record.awaitAura or 0)<=now then target[index]=nil end
   end
   if not next(target)then hotTargets[guid]=nil end
  end
 end
 for guid in pairs(units)do updateGuid(guid)end
end
local function onEvent(_,event,...)
 local handler=handlers[event]
 if handler then return handler(...)end
 if event=='ADDON_LOADED'then if changeBackend()then invalidate()end
 elseif event~='UNIT_TARGET'or (... )=='target'or (... )=='focus'then invalidate()end
end
function B.RegisterCallback(owner,event,fn)
 local set=listeners[event]
 if not set then set={};listeners[event]=set end
 if not set[owner]then watchers=watchers+1 end
 set[owner]=fn
 if not frame then
  frame=CreateFrame('Frame')
  frame:SetScript('OnEvent',onEvent)
 end
 if not mode then
  for _,name in ipairs(rosterEvents)do frame:RegisterEvent(name)end
  frame:RegisterEvent('ADDON_LOADED')
  roster();changeBackend()
 end
end
function B.UnregisterCallback(owner,event)
 local set=listeners[event]
 if not set or not set[owner]then return end
 set[owner]=nil;watchers=watchers-1
 if watchers~=0 then return end
 frame:UnregisterAllEvents()
 if external and external.UnregisterAllCallbacks then external.UnregisterAllCallbacks(B)end
 sendCast(cast,true)
 cast,sent,external,mode,transport=nil,nil,nil,nil,nil
 wipeTable(peerCasts);wipeTable(peerTargets);wipeTable(peerHistory);wipeTable(hotTargets)
end
function B.UnregisterAllCallbacks(owner)
 for event in pairs(listeners)do B.UnregisterCallback(owner,event)end
end
function B.GetLibrary()return B end
local function observed(guid,filter,horizon)
 if not guid then return 0 end
 local now=GetTime()
 local amount,earliest=0,nil
 if filter~=B.HOT_HEALS then
  if cast and cast.guid==guid and cast.ends>now then
   if not horizon or cast.ends<=horizon then amount=cast.amount end
   earliest=cast.ends
  end
  local peers=peerTargets[guid]
  if peers then
   for _,record in pairs(peers)do
    if record.ends>now then
     if not horizon or record.ends<=horizon then amount=amount+record.amount end
     earliest=not earliest and record.ends or math.min(earliest,record.ends)
    end
   end
  end
 end
 if filter~=B.ALL_HEALS-B.HOT_HEALS then
  local target=hotTargets[guid]
  if target then
   for _,record in pairs(target)do
    local first=record.amount and nextHot(record,now)
    if first then
     local last=horizon and math.min(horizon,record.expires)or record.expires
     if first<=last+.05 then
      amount=amount+(math.floor((last-first+.05)/record.interval)+1)*record.amount
     end
     earliest=not earliest and first or math.min(earliest,first)
    end
   end
  end
 end
 return amount,earliest
end
function B:GetHealAmount(guid,filter,horizon)
 local source=external or not mode and availableLibrary()
 if source then
  local theirFilter=filter==self.HOT_HEALS and source.HOT_HEALS
   or filter==self.ALL_HEALS-self.HOT_HEALS and source.ALL_HEALS-source.HOT_HEALS or source.ALL_HEALS
  return nonnegative(source:GetHealAmount(guid,theirFilter,horizon))
 end
 if UnitGetIncomingHeals then
  if filter==self.HOT_HEALS then return 0 end
  local unit=unitFor(guid)
  return unit and nonnegative(UnitGetIncomingHeals(unit))or 0
 end
 local amount=observed(guid,filter,horizon)
 return amount
end
function B:GetHealModifier(guid)
 local source=external or not mode and availableLibrary()
 if source and source.GetHealModifier then return source:GetHealModifier(guid)or 1 end
 return 1
end
function B:GetNextHealAmount(guid,filter)
 local source=external or not mode and availableLibrary()
 if source and source.GetNextHealAmount then return source:GetNextHealAmount(guid,filter)end
 if not source and not UnitGetIncomingHeals then
  local _,first=observed(guid,filter)
  return first
 end
end
end
