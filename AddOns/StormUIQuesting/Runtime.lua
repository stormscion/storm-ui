local createPartyQuestSharing
do
local prefix='StormUIQuest'
local helloPeriod,reportPeriod,lease=4,5,12
local packetLimit,rowsPerPacket,maxParts=230,8,4
local retiredTokenLimit=24
-- V1 hello advertises the session token, sequence and observed tokens.
-- The dungeon scope is sent only after the full roster confirms those tokens.
-- A report carries the agreed token set, a sequence and numbered chunks.
-- Revoke carries only the withdrawn session token.
local function integer(text,max,zero)
 if text=='0'and zero then return 0 end
 if not text or #text>9 or not text:match('^[1-9]%d*$')then return end
 local value=tonumber(text)
 if value<=max then return value end
end
local function token(value)return value and #value==12 and value:match('^[0-9a-f]+$')end
local function tokenList(value)
 if not value or #value>64 then return end
 local last,parts=nil,{}
 for part in value:gmatch('[^,]+')do
  if not token(part)or last and part<=last then return end
  parts[#parts+1]=part;last=part
 end
 if #parts>0 and table.concat(parts,',')==value then return value end
end
local function playerName(name,realm)
 if type(name)~='string'or name==''then return end
 local bare,suffix=name:match('^([^%-]+)%-(.+)$')
 if bare then name,realm=bare,suffix end
 if type(realm)=='string'then realm=realm:lower():gsub('%s','')end
 if name:find('[%s%c|,=]')or realm and realm:find('[%c|,=]')then return end
 return name,realm~=''and realm or nil
end
local function partyRoster()
 if not (GetNumPartyMembers and GetNumRaidMembers and UnitName and UnitGUID)then return nil,'unavailable'end
 local raid,count=GetNumRaidMembers(),GetNumPartyMembers()
 if type(raid)~='number'or raid<0 or raid%1~=0 or type(count)~='number'or count<0 or count>4 or count%1~=0 then
  return nil,'unavailable'
 end
 if raid>0 then return nil,'raid'end
 if count==0 then return nil,'solo'end
 local home=GetRealmName and GetRealmName()
 home=type(home)=='string'and home:lower():gsub('%s','')or nil
 local byName,byGUID,bareCount,keys={},{},{},{}
 local self
 for i=0,count do
  local unit=i==0 and 'player'or 'party'..i
  local guid=UnitGUID(unit)
  local name,realm=playerName(UnitName(unit))
  if type(guid)~='string'or #guid>80 or not guid:match('^[%w%-]+$')or byGUID[guid]or not name then return nil,'unavailable'end
  realm=realm or home
  local bare=name:lower()
  local full=realm and bare..'-'..realm
  if full and byName[full]then return nil,'unavailable'end
  local peer={guid=guid,name=name,bare=bare,realm=realm}
  if full then byName[full]=peer end
  byGUID[guid]=peer
  bareCount[bare]=(bareCount[bare]or 0)+1
  keys[#keys+1]=guid..'='..(full or bare)
  if i==0 then self=guid end
 end
 for _,peer in pairs(byGUID)do
  if bareCount[peer.bare]==1 and peer.realm==home then byName[peer.bare]=peer end
  if peer.realm and (bareCount[peer.bare]>1 or peer.realm~=home)then peer.name=peer.name..'-'..peer.realm end
 end
 table.sort(keys)
 return {key=table.concat(keys,','),byName=byName,byGUID=byGUID,self=self,size=count}
end
local function readRows(text,allowed)
 local rows,last={},0
 for entry in text:gmatch('[^,]+')do
  local id,state,value=entry:match('^(%d+):([ar])([%d?]*)$')
  id=integer(id,999999999)
  if not id or id<=last or not allowed[id]or #rows==rowsPerPacket then return end
  local percent=state=='a'and integer(value,100,true)
  if state=='r'and value~=''or state=='a'and value~='?'and percent==nil then return end
  rows[#rows+1]={id=id,state=state,percent=percent or nil}
  last=id
 end
 if #rows==0 and text~=''or text:sub(1,1)==','or text:sub(-1)==','or text:find(',,',1,true)then return end
 return rows
end
local function encodeRows(ids,records,progress)
 local parts,rows={},{}
 for _,id in ipairs(ids)do
  local record=records[id]
  if record and not record.failed then
   if #rows==rowsPerPacket then
    parts[#parts+1]=table.concat(rows,',');rows={}
    if #parts==maxParts then return end
   end
   rows[#rows+1]=id..':'..(record.done and 'r'or 'a'..(progress(record)or '?'))
  end
 end
 parts[#parts+1]=table.concat(rows,',')
 return parts
end
local function chatSucceeded(ok,result,modern)
 if not ok then return false end
 -- Current C_ChatInfo APIs return enums. Older clients can return a flag or nothing.
 if modern and type(result)=='number'then return result==0 end
 return result~=false and result~=0
end

function createPartyQuestSharing(context,questLog,progress,changed)
 local P={}
 local frame=CreateFrame('Frame')
 local send,modernSend,attemptedRegistration,enabled,session,pendingStop
 local nextSend,serial,lastState=0,0
 local function transport()
  if not attemptedRegistration then
   local method,register=SendAddonMessage,RegisterAddonMessagePrefix
   local modernMethod,modernRegister=type(method)~='function',type(register)~='function'
   if modernMethod then method=C_ChatInfo and C_ChatInfo.SendAddonMessage end
   if modernRegister then register=C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix end
   if type(method)=='function'and type(GetTime)=='function'then
    attemptedRegistration=true
    local registered=not register
    if register then
     local ok,result=pcall(register,prefix)
     registered=chatSucceeded(ok,result,modernRegister)
    end
    if registered then send,modernSend=method,modernMethod end
   end
  end
  return send
 end
 local function transmit(message,now)
  if #message>packetLimit then return end
  nextSend=now+.25
  local ok,result=pcall(send,prefix,message,'PARTY')
  return chatSucceeded(ok,result,modernSend)
 end
 local function retire(peer,value)
  if peer.retired[value]then return true end
  if peer.retiredCount==retiredTokenLimit then return false end
  peer.retiredCount=peer.retiredCount+1
  peer.retired[value]=true
  return true
 end
 local function refreshAgreement(s,now)
  local previous,wasMatched=s.agreed,s.matched
  local tokens={s.token}
  for _,peer in pairs(s.peers)do
   if peer.token then tokens[#tokens+1]=peer.token end
  end
  table.sort(tokens)
  local observed=table.concat(tokens,',')
  if s.observed~=observed then
   s.observed=observed;s.nextHello=math.min(s.nextHello,(s.helloSent or -helloPeriod)+1)
  end
  -- PARTY delivers to the full roster. Every member must confirm the same
  -- set of current sessions before anyone can publish quest data.
  local agreed=#tokens==s.roster.size+1 and tokenList(observed)
  for _,peer in pairs(s.peers)do
   if not agreed or peer.ack~=agreed then agreed=nil;break end
  end
  s.agreed=agreed
  if previous~=agreed then
   s.nextHello=math.min(s.nextHello,(s.helloSent or -helloPeriod)+1)
  end
  local matched=agreed~=nil
  local mismatch
  if matched then
   for _,peer in pairs(s.peers)do
    if peer.scope~=s.scope then
     matched=false
     if peer.scope~='-'then mismatch=true end
    end
   end
  end
  s.matched,s.mismatch=matched,mismatch
  if previous~=agreed or wasMatched~=matched then
   s.batch=nil;s.nextReport=now
   for _,peer in pairs(s.peers)do peer.report,peer.pending=nil,nil end
   return true
  end
  local expired
  for _,peer in pairs(s.peers)do
   if peer.report and now-peer.report.at>=lease then peer.report=nil;expired=true end
   if peer.pending and now-peer.pending.at>=lease then peer.pending=nil end
  end
  return expired
 end
 local function reconcile(now,reset)
  local scope,ids,paused
  if enabled and send then scope,ids,paused=context()end
  local roster,problem
  if send and (scope or pendingStop or session)then roster,problem=partyRoster()end
  if not roster then scope=nil end
  local state=not enabled and 'off'or not send and 'unavailable'or paused or problem or not scope and 'closed'or 'waiting'
  local dirty
  if session then
   for _,peer in pairs(session.peers)do
    if peer.helloAt and now-peer.helloAt>=lease then reset=true;break end
   end
  end
  if session and ids~=session.catalogue then reset=true end
  if session and (reset or session.scope~=scope or session.roster.key~=(roster and roster.key))then
   if roster and roster.key==session.roster.key and session.helloSent then
    pendingStop={token=session.token,roster=roster.key,untilTime=now+2}
   end
   session=nil;dirty=true
  end
  if pendingStop and (not roster or pendingStop.roster~=roster.key or now>=pendingStop.untilTime)then pendingStop=nil end
  if scope and ids and not session then
   local peers,allowed,sorted={},{},{}
   for guid,name in pairs(roster.byGUID)do
    if guid~=roster.self then peers[guid]={name=name.name,retired={},retiredCount=0,budget=12,budgetAt=now}end
   end
   for _,id in ipairs(ids)do
    if type(id)=='number'and id>=1 and id<=999999999 and id%1==0 and not allowed[id]then
     allowed[id]=true;sorted[#sorted+1]=id
    end
   end
   table.sort(sorted)
   if #sorted>0 then
    serial=(serial+1)%65536
    local nonce=('%04x%04x%04x'):format(math.random(0,65535),math.random(0,65535),serial)
    session={scope=scope,roster=roster,peers=peers,ids=sorted,catalogue=ids,allowed=allowed,
     token=nonce,sequence=0,nextHello=now,nextReport=now}
    dirty=true
   end
  end
  if session and refreshAgreement(session,now)then dirty=true end
  if session then
   if session.matched then state='sharing'
   elseif session.mismatch then state='scope'end
  end
  if state~=lastState then dirty=true;lastState=state end
  return dirty
 end
 local function nextSequence(s)
  s.sequence=s.sequence+1
  return s.sequence
 end
 local function tick(now)
  local dirty=reconcile(now)
  local s=session
  if now>=nextSend then
   local records=s and s.matched and s.advertised==s.agreed and s.advertisedScope==s.scope and questLog()
   if s and s.batch and s.batch.records~=records then s.batch=nil end
   if pendingStop then
    transmit('1|X|'..pendingStop.token,now);pendingStop=nil
   elseif s and now>=s.nextHello and not s.batch then
    local scope=s.agreed and s.scope or '-'
    local message=table.concat({'1','H',scope,s.token,nextSequence(s),s.observed},'|')
    if transmit(message,now)then s.helloSent,s.advertised,s.advertisedScope=now,s.observed,scope end
    s.nextHello=now+helloPeriod
   elseif records then
    if not s.batch and now>=s.nextReport then
     local parts=encodeRows(s.ids,records,progress)
     s.nextReport=now+reportPeriod
     if parts then s.batch={parts=parts,index=1,sequence=nextSequence(s),records=records}end
    end
    local batch=s.batch
    if batch then
     local message=table.concat({'1','D',s.token,batch.sequence,s.agreed,batch.index,#batch.parts,batch.parts[batch.index]},'|')
     if transmit(message,now)then batch.index=batch.index+1
     else s.batch=nil end
     if batch.index>#batch.parts then s.batch=nil end
    end
   end
  end
  return dirty
 end
 local function receive(s,peer,message,now)
  local revoked=message:match('^1|X|([^|]+)$')
  if token(revoked)then
   -- A fresh local token invalidates old acknowledgements before the bounded history is discarded.
   if not retire(peer,revoked)then return reconcile(now,true)end
   if peer.token==revoked then peer.token,peer.helloAt,peer.ack=nil,nil,nil end
   return refreshAgreement(s,now)
  end
  local scope,nonce,sequence,ack=message:match('^1|H|([^|]+)|([^|]+)|(%d+)|([^|]+)$')
  if scope then
   sequence=integer(sequence,999999999)
   if (scope~='-'and (#scope>62 or not scope:match("^[EW]:[a-z0-9 .,'%-]+$")))
      or not token(nonce)or nonce==s.token or not sequence or not tokenList(ack)
      or not (','..ack..','):find(','..nonce..',',1,true)or peer.retired[nonce]then return end
   if peer.token==nonce then
    if sequence<=peer.helloSequence then return end
   else
    if peer.token then
     -- A delayed hello from a prior handshake cannot replace a known peer for this token.
     if not (','..ack..','):find(','..s.token..',',1,true)then return end
     if not retire(peer,peer.token)then return reconcile(now,true)end
    end
    peer.token,peer.dataSequence=nonce,nil
   end
   peer.helloSequence,peer.helloAt,peer.ack,peer.scope=sequence,now,ack,scope
   return refreshAgreement(s,now)
  end
  if not s.matched or s.advertised~=s.agreed or s.advertisedScope~=s.scope then return end
  local group,index,total,text
  nonce,sequence,group,index,total,text=message:match('^1|D|([^|]+)|(%d+)|([^|]+)|(%d+)|(%d+)|([^|]*)$')
  if nonce~=peer.token or group~=s.agreed then return end
  sequence,index,total=integer(sequence,999999999),integer(index,maxParts),integer(total,maxParts)
  if not sequence or sequence<=peer.helloSequence or not index or not total or index>total
     or peer.dataSequence and sequence<peer.dataSequence then return end
  local rows=readRows(text,s.allowed)
  if not rows or index<total and #rows~=rowsPerPacket or total>1 and #rows==0 then return end
  if not peer.dataSequence or sequence>peer.dataSequence then
   peer.dataSequence=sequence
   peer.pending={at=now,total=total,parts={},count=0}
  end
  local pending=peer.pending
  if not pending then return end
  local part=pending.parts[index]
  if pending.total~=total or part and part.text~=text then peer.pending=nil;return end
  if part then return end
  pending.parts[index]={rows=rows,text=text}
  pending.count=pending.count+1
  if pending.count~=total then return end
  peer.pending=nil
  local fragments={}
  for i,fragment in ipairs(pending.parts)do fragments[i]=fragment.text end
  local contents=table.concat(fragments,'|')
  if peer.report and peer.report.contents==contents then
   peer.report.at=now
   return
  end
  -- Only a complete, ordered snapshot can establish that a quest is absent.
  local report,last={},0
  for _,fragment in ipairs(pending.parts)do
   for _,row in ipairs(fragment.rows)do
    if row.id<=last then return end
    report[row.id]=row;last=row.id
   end
  end
  peer.report={rows=report,at=now,contents=contents}
  return true
 end
 function P.Refresh(reset)
  if send and reconcile(GetTime(),reset)then changed()end
 end
 function P.Apply(wanted)
  if enabled==wanted then return end
  enabled=wanted
  local available
  if enabled and transport()then
   local ok,result=pcall(frame.RegisterEvent,frame,'CHAT_MSG_ADDON')
   available=ok and result~=false and result~=0
  end
  if enabled and not available then send=nil end
  for _,event in ipairs({'PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE'})do
   if available then pcall(frame.RegisterEvent,frame,event)
   else frame:UnregisterEvent(event)end
  end
  if not available then frame:UnregisterEvent('CHAT_MSG_ADDON')end
  P.Refresh()
  if available or pendingStop then
   frame:SetScript('OnUpdate',function(self,elapsed)
    self.elapsed=(self.elapsed or 0)+elapsed
    if self.elapsed<.25 then return end
    self.elapsed=0
    if tick(GetTime())then changed()end
    if not enabled and not pendingStop then self:SetScript('OnUpdate',nil)end
   end)
  else frame:SetScript('OnUpdate',nil)end
  if not send then lastState=enabled and 'unavailable'or 'off';changed()end
 end
 function P.Status()
  local s=session
  local status={state=lastState or 'off',peers={},reported=0}
  if not s then return status end
  for _,peer in pairs(s.peers)do
   local rows=peer.report and peer.report.rows
   status.peers[#status.peers+1]={name=peer.name,rows=rows}
   if rows then status.reported=status.reported+1 end
  end
  table.sort(status.peers,function(a,b)return a.name<b.name end)
  return status
 end
 frame:SetScript('OnEvent',function(_,event,tag,message,channel,sender)
  if event~='CHAT_MSG_ADDON'then P.Refresh(event=='PARTY_MEMBERS_CHANGED');return end
  if not enabled or not send or tag~=prefix or channel~='PARTY'or type(message)~='string'or #message>packetLimit
      or type(sender)~='string'or #sender>128 then return end
  local now=GetTime()
  local dirty=reconcile(now)
  if session then
   local name,realm=playerName(sender)
   local member=name and session.roster.byName[name:lower()..(realm and '-'..realm or '')]
   local peer=member and session.peers[member.guid]
   if peer then
    peer.budget=math.min(12,peer.budget+(now-peer.budgetAt)*3);peer.budgetAt=now
    if peer.budget>=1 then
     peer.budget=peer.budget-1
     if receive(session,peer,message,now)then dirty=true end
    end
   end
  end
  if dirty then changed()end
 end)
 return P
end
end
do
local E=EpochModsStormscion
local L,D,M,V,T=E.QuestingLoader,E.QuestData,E.QuestModel,E.QuestViews,E.QuestTracking
local R={}
E.Questing=R
local driver=CreateFrame('Frame')
local events={'PLAYER_ENTERING_WORLD','QUEST_LOG_UPDATE','QUEST_WATCH_UPDATE','QUEST_ACCEPTED',
 'PLAYER_LEVEL_UP','WORLD_MAP_UPDATE','ZONE_CHANGED_NEW_AREA','ZONE_CHANGED','MINIMAP_ZONE_CHANGED',
 'MINIMAP_UPDATE_ZOOM','MINIMAP_UPDATE_TRACKING','UI_SCALE_CHANGED','DISPLAY_SIZE_CHANGED','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED',
 'SKILL_LINES_CHANGED','PLAYER_CONTROL_LOST','PLAYER_CONTROL_GAINED','GOSSIP_SHOW','QUEST_GREETING','QUEST_DETAIL'}
local active,provider,settings,hooks
local job,dirty,snapshotDirty,pendingFocus,tooltipRequest,offerRequest
local logFocus
local miniPoints,miniToken={},nil
local positionAttempt,settingMiniMap,miniElapsed,miniRemote
local completedRequested,historyPaused
local historyAt,historyDue
local changedAt,buildingSnapshot,readAt,combatSnapshotDirty
local combatMiniDirty,combatMiniJob,combatMiniDeferred
local lastWorldScope
local badgeZoneToken
local nameplateCache={}
local objectOfferZone,objectOffers,objectOfferRequest
local nativeOfferZone,nativeOffers,nativeOfferRequest
local observedOffers={}
local overviewOffers
local dungeonSelection
local party,partyCatalogue
local starts,starterIDs,turnIns,turnInIDs={},{},{},{}
local B=E.ProgressBanners
local completionEnabled,completionBaseline
local function resetCompletionNotice()
 completionBaseline=nil;B.Clear('quest')
end
local function shown(frame)return frame and frame:IsVisible()end
local function tracking()return L.HasTracking(settings)or T.SearchVisible(settings)end
local function tracksCoins()return provider=='Epoch' and L.TrackingEnabled(settings,'coins')end
local function watchBags()
 if tracksCoins()or next(M.componentStock)then driver:RegisterEvent('BAG_UPDATE')
 else driver:UnregisterEvent('BAG_UPDATE')end
end
local function openWorld()return shown(WorldMapFrame)and (settings.worldMap~=false or tracking())end
local function onTaxi()
 local taxi=UnitOnTaxi and UnitOnTaxi('player')
 return taxi==true or taxi==1
end
local function openMini()
 return shown(Minimap)and (settings.minimap~=false or tracking())and not onTaxi()and (not IsInInstance or not IsInInstance())
end
local function miniOffers()return settings.minimap~=false and L.MapOffers(settings,'minimap')and openMini()end
local function wantsBadges()return settings.nameplateIcons~=false and E.ModuleEnabled('nameplates')end
local function activeCount()
 if not GetNumQuestLogEntries then return 0 end
 local entries,quests=GetNumQuestLogEntries()
 return quests or entries or 0
end
local function wantsBackgroundSnapshot()
 -- Keep the last snapshot eligible for one final refresh when its quests leave the log.
 return (completionEnabled or wantsBadges()or E.Nearby and E.Nearby.UsesQuestGoals())and (#M.order>0 or activeCount()>0)
end
local function updateNeeded()
 return openWorld()or miniOffers()or (openMini()and (tracking()or activeCount()>0 or next(starterIDs)))or (wantsBadges()and activeCount()>0)
  or combatMiniDirty and not combatMiniDeferred and openMini()
  or snapshotDirty and (R.focus~=nil or wantsBackgroundSnapshot())
  or tooltipRequest~=nil or offerRequest~=nil or objectOfferRequest~=nil or pendingFocus~=nil or L.searchPending~=nil
end
local function wake()
 if active and updateNeeded()then driver:SetScript('OnUpdate',R.Tick)end
end
local function cancelJob()
 if combatMiniJob then combatMiniDirty=true;combatMiniJob=nil end
 job=nil
 if buildingSnapshot then buildingSnapshot=nil;snapshotDirty=true end
end
local function redraw(invalidate)
 if invalidate then cancelJob();V.HideWorld()end
 combatMiniDeferred=nil
 dirty=true;wake()
end
local function offeredBy(quest,kind,id)
 local offers=kind=='U'and observedOffers[id]
 return not offers or offers[V.NativeMiniLabel(quest.title)]==true
end
local function sameKeys(a,b)
 for key in pairs(a)do if not b[key]then return false end end
 for key in pairs(b)do if not a[key]then return false end end
 return true
end
local function gossipOffers(count,...)
 -- The 3.3.5 FrameXML receives title, level and trivial flag for each offer.
 if select('#',...)~=count*3 then return end
 local offers={}
 for i=1,count*3,3 do
  local title=V.NativeMiniLabel((select(i,...)))
  if not title or title==''then return end
  offers[title]=true
 end
 return offers
end
local function observeOffers(event)
 local locale=GetLocale and GetLocale()
 -- The bundled data uses English quest titles. Localized names cannot prove absence.
 if locale and locale~='enUS'and locale~='enGB'then return end
 local id=M.NPCId(UnitGUID('npc'))
 if not id or not D.NPCOffers(id)then return end
 local previous=observedOffers[id]
 local offers
 if event=='QUEST_DETAIL'then
  -- A direct detail window proves only the title it displays.
  local title=previous and GetTitleText and V.NativeMiniLabel(GetTitleText())
  if not title or title==''or previous[title]then return end
  previous[title]=true
 elseif event=='GOSSIP_SHOW'then
  if not GetNumGossipAvailableQuests or not GetGossipAvailableQuests then return end
  local count=GetNumGossipAvailableQuests()
  if type(count)~='number'or count<0 or (count==0 and GossipFrame and not shown(GossipFrame))then return end
  offers=gossipOffers(count,GetGossipAvailableQuests())
 else
  if not GetNumAvailableQuests or not GetAvailableTitle then return end
  local count=GetNumAvailableQuests()
  if type(count)~='number'or count<0 or (count==0 and QuestFrameGreetingPanel and not shown(QuestFrameGreetingPanel))then return end
  offers={}
  for i=1,count do
   local title=V.NativeMiniLabel(GetAvailableTitle(i))
   if not title or title==''then return end
   offers[title]=true
  end
 end
 if event~='QUEST_DETAIL'then
  if not offers or previous and sameKeys(offers,previous)then return end
  observedOffers[id]=offers
 end
 if job then cancelJob()end
 overviewOffers=nil
 V.ClearNativeMini();miniElapsed=.125;redraw(false)
end
local function hiddenOnMap(key)
 return type(settings.hiddenMaps)=='table'and settings.hiddenMaps[key]==true
end
local function pinsHidden(key)
 return hiddenOnMap(key)and not (logFocus and logFocus.reveal)
end
local function snapshot()
 local combat=InCombatLockdown()
 if combat then
  if not combatMiniDirty then changedAt=GetTime()end
  combatSnapshotDirty,snapshotDirty,combatMiniDirty=true,true,true
  redraw(false)
  return
 end
 -- A native header expansion can reenter the event handler during the read.
 if buildingSnapshot and (not completionEnabled or coroutine.running()==job)then return end
 -- A delayed header update can follow the read, but an empty log must clear the old snapshot.
 if not completionEnabled and readAt and GetTime()-readAt<.05 and activeCount()>0 then return end
 snapshotDirty=true;changedAt=GetTime();dirty=true
 wake()
end
local function replayCombatWorld(scope)
 if openWorld()and InCombatLockdown()then
  V.ReplayWorld(scope,R.focus,settings.trackedOnly,scope and pinsHidden(scope),settings.worldMap~=false,L.MapPinScale(settings))
 end
end
local function hideRemoteMini()
 if not miniRemote then
  miniRemote=true
  V.HideMini()
 end
end
local function worldChanged()
 if not active or settingMiniMap then return end
 party.Refresh()
 local scope=V.WorldScope()
 local opened=openWorld()
 local localMap=miniToken and miniToken==V.Token()
 if not opened and not pendingFocus and localMap and V.PlayerPosition(miniToken)then
  miniElapsed=.125
  if combatMiniDirty then combatMiniDeferred=nil;wake()
  elseif miniRemote then wake()end
  return
 end
 if scope~=lastWorldScope or pendingFocus or not opened then
  if scope~=lastWorldScope then V.CloseDungeonDetails()end
  lastWorldScope=scope
  -- Browsing another map can invalidate the projection, but the local pins
  -- can be reused when the client returns to their map, even during combat.
  if miniToken and not localMap then hideRemoteMini()end
  if not shown(WorldMapFrame)then positionAttempt=nil end
  miniElapsed=.125
  redraw(true)
 elseif opened and not onTaxi()then
  -- The map may report a new size and the same token after a zoom mode change.
  redraw(false)
 end
 if opened then replayCombatWorld(scope)end
end
local function relatedMap(ref,city)
 if city and (not city.npcsOnly or ref.kind=='U')then return city end
end
local function point(detail,token,buckets,overview,clustering,spawns,yield,zoneMap,city,staticSpawns)
 if not token and not overview then return end
 local ref=detail.ref
 city=relatedMap(ref,city)
 local exact=clustering<3 or detail.style=='objective'
 local project=city and (ref.points:find(city.token..'[@,]')or exact and city.spawns and city.spawns[ref.kind..ref.id])
 local localPoints=project and {}
 local function collect(x,y,entry,source,zone)
  V.Collect(buckets,x,y,entry,source,overview,zone,clustering,zoneMap,nil,staticSpawns)
  if localPoints then localPoints[#localPoints+1]={x=x,y=y,source=source}end
 end
 if not exact or not spawns or not V.ExactPoints(detail,spawns,collect,yield)then
  V.Points(detail,token,collect,overview)
 end
 if not localPoints then return end
 -- Combine both maps' coordinate rounding in units of the destination map.
 local toleranceX,toleranceY=math.max(10,5*(1+city.scaleX)),math.max(10,5*(1+city.scaleY))
 local function collectCity(x,y,entry,source)
  x,y=math.floor(city.offsetX+x*city.scaleX+.5),math.floor(city.offsetY+y*city.scaleY+.5)
  if x<0 or x>10000 or y<0 or y>10000 then return end
  for _,localPoint in ipairs(localPoints)do
   local other=localPoint.source
   if (not source and not other or source and other and source.kind==other.kind and source.id==other.id)
      and math.abs(x-localPoint.x)<=toleranceX and math.abs(y-localPoint.y)<=toleranceY then return end
  end
  V.Collect(buckets,x,y,entry,source,nil,token,clustering,zoneMap,nil,staticSpawns)
 end
 if not exact or not city.spawns or not V.ExactPoints(detail,city.spawns,collectCity,yield)then
  V.Points(detail,city.token,collectCity)
 end
end
local function includes(quest,focus,preferFocused)
 if focus then return quest.id==focus end
 return not settings.trackedOnly or quest.watched or quest.done and quest.lowLevel
  or preferFocused and quest.id==R.focus
end
local function localSpawns(token,clustering,staticSpawns,focus,preferFocused)
 if not token then return end
 if clustering<3 then return D.Spawns(token)end
 if D.provider~='Epoch'and not staticSpawns then return end
 -- Medium uses the same grouping on recorded objective spawns instead of
 -- starting with the summary's few representative points.
 local grouped,plain=token..'@',token..','
 for _,id in ipairs(M.order)do
  local quest=M.active[id]
  if includes(quest,focus,preferFocused)then
   for _,detail in ipairs(quest.draw)do
    local points=detail.ref.points
    if detail.style=='objective'and (points:find(grouped,1,true)or points:find(plain,1,true))then
     return D.Spawns(token)
    end
   end
  end
 end
end
local function activePoints(buckets,token,yield,overview,clustering,spawns,zoneMap,city,staticSpawns)
 if not token and not overview then return end
 local focus=(overview or zoneMap)and R.focus
 for _,id in ipairs(M.order)do
  local quest=M.active[id]
  if includes(quest,focus,not overview and not zoneMap)then
   for _,detail in ipairs(quest.draw)do
    if (not focus or not logFocus or detail.style~='pending')and (detail.style~='turnin'or not turnIns[id])then
     point(detail,token,buckets,overview,clustering,spawns,yield,zoneMap,city,staticSpawns)
    end
   end
  end
  yield()
 end
end
local function requestHistory()
 if completedRequested or historyPaused or InCombatLockdown()then return end
 local now=GetTime()
 if historyAt and now-historyAt<2 then historyDue=historyAt+2;return end
 historyDue=nil
 if QueryQuestsCompleted and GetQuestsCompleted then
  completedRequested=true;historyAt=now
  driver:RegisterEvent('QUEST_QUERY_COMPLETE')
  QueryQuestsCompleted()
 else historyPaused=true end
end
local function playerInstance()
 local name,kind,difficulty,_,size
 if GetInstanceInfo then name,kind,difficulty,_,size=GetInstanceInfo()end
 if kind=='party'or kind=='raid'then return name,kind,difficulty,size end
end
function R.DungeonContext()
 local name,kind,difficulty,size=playerInstance()
 local area=GetCurrentMapAreaID and GetCurrentMapAreaID()
 local token=GetMapInfo and GetMapInfo()
 local browsed=D.BrowsedDungeon(area,token)
 if dungeonSelection and area and area>0 and area~=dungeonSelection[1]then dungeonSelection=nil end
 if browsed and dungeonSelection and not D.SameInstance(browsed,dungeonSelection[2])then dungeonSelection=nil end
 browsed=browsed or dungeonSelection and dungeonSelection[2]
 if browsed and not D.SameInstance(name,browsed)then return browsed end
 return name,kind,difficulty,size
end
local function partyContext()
 if not active or settings.worldMap==false or settings.dungeonPrepCollapsed==true or not shown(WorldMapFrame)
    or InCombatLockdown()or not partyCatalogue or not V.DungeonPartyVisible(partyCatalogue.name)then return end
 local name,kind=R.DungeonContext()
 if kind=='raid'or select(2,playerInstance())=='raid'then return nil,nil,'raid'end
 if not D.SameInstance(name,partyCatalogue.name)then return end
 local key=D.InstanceKey(name)
 local pack=provider=='Epoch'and 'E'or provider=='Standard'and 'W'
 if pack and key and #key<=60 and key:match("^[a-z0-9 .,'%-]+$")then
  return pack..':'..key,partyCatalogue.ids
 end
end
party=createPartyQuestSharing(partyContext,function()
 if not snapshotDirty and not buildingSnapshot and M.partyLogComplete then return M.active end
end,M.PartyObjectivePercent,function()
 if V.RefreshDungeonParty then V.RefreshDungeonParty()end
end)
function R.DungeonPartyStatus()
 return party.Status()
end
function R.SetDungeonPartySharing(wanted)
 if not active or InCombatLockdown()then return end
 settings.dungeonPartySharing=wanted==true
 party.Apply(settings.dungeonPartySharing)
end
function R.RefreshDungeonParty()
 party.Refresh()
end
local function dungeonEndpoint(quest,role,faction,checkAvailability)
 local source,point
 for _,ref in ipairs(quest.refs)do
  if ref.role==role and D.GiverAllowed(ref.kind,ref.id,faction)
     and (not checkAvailability or offeredBy(quest,ref.kind,ref.id))then
   source=source or ref
   for _,location in ipairs(D.CanonicalLocations(ref))do
    if location.map and location.map[3] and location.map[3]~=''then
     source,point=ref,D.TrackedEndpointLocation(location)
     break
    end
   end
   if point then break end
  end
 end
 return source,point
end
local function dungeonOffer(quest,state,faction,status,checkAvailability)
 local source,point=dungeonEndpoint(quest,'S',faction,checkAvailability)
 local event=not point and D.DungeonEvent(quest,source)
 if source or event or status then
  return {quest=quest,ref=source,point=point,state=state,event=event,status=status or 'notStarted'}
 end
end
local function dungeonQuestStatus(id)
 local progress=M.active[id]
 if progress then return progress.done and 'ready'or 'active',progress end
 if M.complete and M.complete[id]or M.inferred[id]then return 'completed' end
end
local function updateDungeonMarkers()
 for id in pairs(starterIDs)do
  if M.active[id]or M.complete and M.complete[id]then starts[id],starterIDs[id]=nil,nil
  elseif not starts[id]then
   local quest=D.Quest(id)
   if quest then
    local offer=dungeonOffer(quest,'available',UnitFactionGroup and UnitFactionGroup('player'))
    if offer and offer.point then starts[id]=offer end
   end
  end
 end
 for id in pairs(turnInIDs)do
  if dungeonQuestStatus(id)~='ready'then turnIns[id],turnInIDs[id]=nil,nil
  elseif not turnIns[id]then
   local quest=D.Quest(id)
   if quest then
    local ref,point=dungeonEndpoint(quest,'F',UnitFactionGroup and UnitFactionGroup('player'))
    if point then turnIns[id]={quest=quest,ref=ref,point=point}end
   end
  end
 end
end
local function collectDungeonMarkers(buckets,token,overview,zoneMap,city,focus)
 local givers
 for _,offer in pairs(starts)do
  local x,y
  if not focus and M.QuestVisible(offer.quest,settings)then x,y=V.ProjectStarter(offer.point,token,overview,city)end
  if x then
   local ref=offer.ref
   V.Collect(buckets,x,y,{quest=offer.quest,ref=ref,style='trackedStart',offer=offer.state},
    nil,overview,offer.point.token,1,zoneMap)
   if not overview then
    givers=givers or {}
    givers[ref.kind..ref.id]={x=x,y=y}
   end
  end
 end
 for id,finish in pairs(turnIns)do
  local x,y
  if (not focus or id==focus)and M.QuestVisible(finish.quest,settings)then
   x,y=V.ProjectStarter(finish.point,token,overview,city)
  end
  if x then
   V.Collect(buckets,x,y,{quest=finish.quest,ref=finish.ref,style='trackedTurnIn'},
    nil,overview,finish.point.token,1,zoneMap)
  end
 end
 return givers
end
local function dungeonMatchesCharacter(quest,context)
 if not M.QuestIdentityMatches(quest,context)then return false end
 local foreignStarter
 for _,ref in ipairs(quest.refs)do
  if ref.role=='S'then
   if D.GiverAllowed(ref.kind,ref.id,context.faction)then return true end
   foreignStarter=true
  end
 end
 return not foreignStarter
end
-- Walk the unmet branches, including outdoor and other-instance lead-ins.
-- Prefer an actionable alternative, and never loop on a cyclic data record.
local function dungeonPrerequisiteStarter(offer,context,checkpoint)
 local seen,queue,at={[offer.quest.id]=true},{offer.prerequisites},1
 local fallback
 while queue[at]do
  for value in queue[at]:gmatch('%d+')do
   local id=tonumber(value)
   if not (seen[id]or context.active[id]or context.complete[id]or context.inferred[id])then
    seen[id]=true
    local quest=D.Quest(id)
    if not quest then offer.missingStep=true
    elseif dungeonMatchesCharacter(quest,context)then
     local prior=M.MissingQuestPrerequisites(quest,context)
     if prior then queue[#queue+1]=prior
     elseif M.QuestVisible(quest,settings)then
      local state=M.OfferState(quest,context,true)
      local starter=dungeonOffer(quest,state,context.faction,nil,true)
      if starter and (starter.point or starter.event)then
       if state=='available'or state=='trivial'then return starter end
       fallback=fallback or starter
      end
     end
    end
    checkpoint()
   end
  end
  at=at+1
 end
 return fallback
end
function R.DungeonQuests(name,kind,difficulty,size,checkpoint)
 local ids=D.InstanceQuestIDs(name,checkpoint)
 local info={difficulty=difficulty,partyIDs=ids,partyOffers={}}
 if not ids then
  info.unavailable=not (D.selected and D.selected.categories)and 'Quest index unavailable'or 'No quest data for this dungeon'
  return {},info
 end
 local historyStatus
 if not M.complete then
  requestHistory()
  historyStatus=historyPaused and 'Quest history unavailable'or 'Checking quest history…'
 end
 -- Character restrictions affect catalogue membership. Progress and
 -- requirements that can still be met only affect pickup status.
 local context=M.EligibilityContext()
 local offers={}
 for _,id in ipairs(ids)do
  local quest=D.Quest(id)
  if not quest then
   info.partial=true
   local active=context.active[id]
   if active then quest={id=id,title=active.title,level=active.logLevel or 0,refs={},skill=0}end
  end
  if quest and (context.active[id]or dungeonMatchesCharacter(quest,context))then
   local status,progress=dungeonQuestStatus(id)
   local state=not status and M.OfferState(quest,context,true)
   local raidSize=quest.category and tonumber(quest.category:match('^Raid %((%d+)%)$'))
   local normal=kind=='party'and difficulty==1 or kind=='raid'and (difficulty==1 or difficulty==2)
   local difficultyRequirement=quest.category=='Heroic'and normal and 'Requires Heroic difficulty'
    or raidSize and size and size~=0 and size~=raidSize and ('Requires a %d-player raid'):format(raidSize)
   local offer
   if status or not difficultyRequirement and (state=='available'or state=='trivial')then
    offer=dungeonOffer(quest,state,context.faction,status,not status)
   end
   if not offer then
    offer=dungeonOffer(quest,state,context.faction,'unavailable')
    offer.prerequisites,offer.needsPrior=M.MissingQuestPrerequisites(quest,context)
    if offer.needsPrior=='missing'then
     offer.prerequisiteStarter=dungeonPrerequisiteStarter(offer,context,checkpoint)
    end
    offer.reason=(not M.QuestProfessionMatches(quest,context)and 'Profession requirement not met')or difficultyRequirement
     or (quest.level>context.level and 'Level requirement not met')
     or (quest.maximum>0 and context.level>quest.maximum and ('Maximum level %d'):format(quest.maximum))
     or (not context.complete and historyStatus)
     or (not offer.ref and not offer.event and 'Starter data unavailable')
    if historyStatus then
     info.history=historyStatus
     if offer.reason==historyStatus then offer.status='unknown'end
    end
   end
   offer.progress=progress
   offer.preparation=status or (offer.needsPrior=='missing'and 'missing')
    or (offer.status=='notStarted'and 'available')or 'unavailable'
   offer.mapHidden=not M.QuestVisible(quest,settings)
   if status=='ready'then
    local ref,point=dungeonEndpoint(quest,'F',context.faction)
    if point then offer.finish={quest=offer.quest,ref=ref,point=point}end
   end
   offers[#offers+1]=offer
  else
   info.partyOffers[#info.partyOffers+1]={
    quest=quest or {id=id,title=('Quest #%d'):format(id),level=0,refs={}},
    status='unavailable',partyOnly=true,mapHidden=true,
    reason=quest and 'Unavailable for this character'or 'Quest record unavailable',
   }
  end
  checkpoint()
 end
 table.sort(offers,function(a,b)
  if (a.status=='unavailable')~=(b.status=='unavailable')then return b.status=='unavailable'end
  if a.quest.level~=b.quest.level then return a.quest.level<b.quest.level end
  if a.quest.title~=b.quest.title then return a.quest.title<b.quest.title end
  return a.quest.id<b.quest.id
 end)
 if info.partial and #offers==0 then info.unavailable='Quest records unavailable' end
 return offers,info
end
local function dungeonQuests()
 local name,kind,difficulty,size=R.DungeonContext()
 if not name then return end
 local offers,info=R.DungeonQuests(name,kind,difficulty,size,coroutine.yield)
 return name,offers,info
end
local function visitStarters(ids,eligibility,visit,checkpoint,seen)
 for entry in ids:gmatch('%d+')do
  local id=tonumber(entry)
  if not (starterIDs[id]or eligibility.active[id]or eligibility.complete[id]or eligibility.inferred[id]or seen and seen[id])then
   if seen then seen[id]=true end
   local row=D.Quest(id,true)
   local state=row and M.OfferState(row,eligibility)
   if state then
    local r,g,b=M.TitleColor(row)
    for _,ref in ipairs(D.Quest(id).refs)do
     if ref.role=='S'and ref.kind~='I'and D.GiverAllowed(ref.kind,ref.id,eligibility.faction)
        and offeredBy(row,ref.kind,ref.id)then
      visit({quest=row,style='start',ref=ref,offer=state,r=r,g=g,b=b})
     end
    end
   end
  end
  checkpoint()
 end
end
local function starters(token,buckets,yield,clustering,spawns,zoneMap,city,givers)
 if not token or not M.complete or zoneMap and R.focus then return end
 local ids=D.Starters(token)
 local cityIDs=city and D.Starters(city.token)
 if cityIDs then ids=ids and (ids..','..cityIDs)or cityIDs end
 if not ids then return end
 visitStarters(ids,M.EligibilityContext(settings),function(detail)
  local ref=detail.ref
  local marked=givers and givers[ref.kind..ref.id]
  if marked then V.Collect(buckets,marked.x,marked.y,detail,nil,nil,token,clustering,zoneMap)
  else point(detail,token,buckets,nil,clustering,spawns,yield,zoneMap,city)end
 end,yield,cityIDs and {})
end
local offerColors={{.58,.58,.58},{.25,.80,.25},{1,.82,.12},{1,.49,.18},{1,.15,.15}}
local function busiestOfferPoint(points,map)
 -- Prefer the most quests at a real location. Use nearby givers to break ties.
 local radius=160
 local best,bestScore
 for i,point in ipairs(points)do
  if not best or point.count>=best.count then
   local score=0
   for direction=-1,1,2 do
    local j=i+direction
    while points[j]do
     local other=points[j]
     local dx=(point.location.x-other.location.x)*map[1]/10000
     if math.abs(dx)>=radius then break end
     local dy=(point.location.y-other.location.y)*map[2]/10000
     local distance=(dx*dx+dy*dy)/(radius*radius)
     if distance<1 then score=score+other.count*(1-distance)end
     j=j+direction
    end
   end
   if not best or point.count>best.count or score>bestScore then
    best,bestScore=point,score
   end
  end
 end
 return best
end
local function zoneOfferCluster(zone,map,ids,eligibility,yield)
 local members,points,locations,tallies={},{},{},{}
 local checked,total=0,0
 visitStarters(ids,eligibility,function(detail)
  local id=detail.quest.id
  for _,location in ipairs(D.CanonicalLocations(detail.ref))do
   if location.token==zone then
    if not members[id]then
     local level=(M.QuestLevel(detail.quest)or eligibility.level)-eligibility.level
     local tier=detail.offer=='trivial'and 1 or level>4 and 5 or level>2 and 4 or level< -2 and 2 or 3
     tallies[tier]=(tallies[tier]or 0)+1
     members[id]=detail;total=total+1
    end
    local key=location.x*10001+location.y
    local point=locations[key]
    if not point then
     point={location=location,seen={},count=0,detail=detail}
     locations[key]=point;points[#points+1]=point
    end
    if not point.seen[id]then
     point.seen[id]=true;point.count=point.count+1
    end
   end
  end
 end,function()
  checked=checked+1
  if checked%12==0 then yield()end
 end)
 table.sort(points,function(a,b)
  if a.location.x==b.location.x then return a.location.y<b.location.y end
  return a.location.x<b.location.x
 end)
 local color,majority
 for tier,rgb in ipairs(offerColors)do
  local votes=tallies[tier]
  if votes and (not majority or votes>=majority)then color,majority=rgb,votes end
 end
 local hub=busiestOfferPoint(points,map)
 return {members=members,hub=hub and {location=hub.location,detail=hub.detail},total=total,color=color}
end
local function currentOverviewOffers()
 local cache=overviewOffers
 if cache and cache.active==M.active and cache.complete==M.complete then return cache end
end
local function summarizeOffers(scope,token,overview,yield)
 if not M.complete then return end
 local cache=currentOverviewOffers()
 if not cache then
  cache={active=M.active,complete=M.complete,zones={},scopes={}}
  overviewOffers=cache
 end
 if cache.scopes[scope]then return cache.scopes[scope]end
 local eligibility=M.EligibilityContext(settings)
 local result={}
 for zone,ids in pairs(D.selected.starters)do
  local map=D.Map(zone)
  if map and V.IncludesOverviewZone(map,token,overview)then
   local data=cache.zones[zone]
   if not data then data=zoneOfferCluster(zone,map,ids,eligibility,yield);cache.zones[zone]=data end
   local hub=data.hub
   local x,y
   if hub then x,y=V.ProjectStarter(hub.location,token,overview)end
   if x then
    local detail=hub.detail
    local entry={key='offers:'..zone,style='start',symbol='start',x=x,y=y,zone=map[3],
     mapToken=zone,overview=overview,overviewOffer=true,questCount=data.total}
    if data.total==1 then
     entry.offer,entry.firstQuest,entry.details,entry.count=detail,detail,{detail},1
    else
     local color=data.color
     entry.offer,entry.members={r=color[1],g=color[2],b=color[3]},data.members
     entry.offerHub=detail.ref.name
    end
    result[#result+1]=entry
   end
   yield()
  end
 end
 table.sort(result,function(a,b)return a.mapToken<b.mapToken end)
 cache.scopes[scope]=result
 return result
end
local function buildNativeOffers(token)
 local index={}
 local function add(label,detail)
  if not label or label==''then return end
  local matches=index[label]
  if not matches then matches={};index[label]=matches end
  matches[#matches+1]=detail
 end
 for raw in (D.Starters(token)or ''):gmatch('%d+')do
  local quest=D.Quest(tonumber(raw))
  for _,ref in ipairs(quest and quest.refs or {})do
   if ref.role=='S'and (ref.kind=='U'or ref.kind=='O')and (';'..ref.points):find(';'..token..',',1,true)then
    local name,title=V.NativeMiniLabel(ref.name),V.NativeMiniLabel(quest.title)
    local detail={quest=quest,ref=ref,title=title}
    add(title,detail)
    if name~=title then add(name,detail)end
   end
  end
  coroutine.yield()
 end
 return index
end
function R.NativeMiniOffer(token,label,unitID,emit)
 if not miniOffers()then return end
 if nativeOfferZone~=token then
  if not InCombatLockdown()and nativeOfferRequest~=token then nativeOfferRequest=token;redraw(false)end
  return
 end
 local rows=nativeOffers[label]
 if not rows then return end
 local context=M.EligibilityContext(settings)
 local matches,key={},nil
 for _,row in ipairs(rows)do
  local quest,ref=row.quest,row.ref
  if (not unitID or ref.kind=='U'and ref.id==unitID)and D.GiverAllowed(ref.kind,ref.id,context.faction)
     and M.QuestVisible(quest,settings)then
   local active=context.active[quest.id]
   local identified=row.title==label or ref.kind=='O'and #rows==1
   local sourceOffers=offeredBy(quest,ref.kind,ref.id)
   local offer=sourceOffers and M.OfferState(quest,context)
   if not offer and identified then
    if active and not active.failed then quest,offer=active,'active'
    elseif sourceOffers and not quest.blocked
       and not(active or context.complete and context.complete[quest.id]or context.inferred[quest.id])
       and not (settings.hideLowLevelOffers and M.IsLowLevelOffer(quest,context))
       and M.CharacterCanAccept(quest,context)then
     offer=quest.level>context.level and 'upcoming'or 'native'
    end
   end
   if offer then
    local endpoint=ref.kind=='O'and -ref.id or ref.id
    if key and key~=endpoint then return end
    key=endpoint
    matches[#matches+1]={quest=quest,ref=ref,style='start',offer=offer}
   end
  end
 end
 for _,detail in ipairs(matches)do emit(detail)end
end
local function firstLocation(quest,here)
 if quest.failed then return end
 local preferred
 local city=here and D.CityProjection(here)
 for _,detail in ipairs(quest.draw or {})do
  if detail.style~='pending'then
   for _,point in ipairs(D.CanonicalLocations(detail.ref))do
    if point.x<=10000 and point.y<=10000 then
     if here and V.ProjectStarter(point,here,nil,relatedMap(detail.ref,city))then return here end
     if not preferred and D.HasMap(point.token)then preferred=point.token end
    end
   end
  end
 end
 return preferred
end
local function selectQuestZone(token)
 local map=D.Map(token)
 if not map then return end
 if SetMapByID and map[4] then SetMapByID(map[4]);return true end
 if SetMapZoom and GetMapContinents and GetMapZones then
  for continent=1,select('#',GetMapContinents())do
   for zone,name in ipairs({GetMapZones(continent)})do
    if name==map[3]then SetMapZoom(continent,zone);return true end
   end
  end
 end
end
local function settleFocus()
 if not R.focus then return end
 local quest=M.active[R.focus]
 if quest then
  if quest.done then return end
  for _,detail in ipairs(quest.draw)do
   if detail.style=='handoff'or detail.style=='objective'then return end
  end
 end
 R.focus,pendingFocus,logFocus=nil,nil,nil
end
local function displayFocus()
 local request=pendingFocus;pendingFocus=nil
 if not request or not openWorld()then return end
 local quest=M.active[request.id]
 local _,here,overview=V.WorldScope()
 if overview then here=nil end
 local token=quest and (request.token or firstLocation(quest,here))
 if not token then
  E.Print('Quest locations are unavailable for this objective.')
  R.focus,logFocus=nil,nil
 elseif token~=here then selectQuestZone(token)end
end
local function giverOffers(tooltip,id,guid,budget)
 local ids=settings.npcOffers~=false and D.NPCOffers(id)
 if not ids or budget<=0 then return end
 if not M.complete then
  if not historyPaused then offerRequest={frame=tooltip,id=id,guid=guid,budget=budget};requestHistory();wake()end
  return
 end
 local context=M.EligibilityContext(settings)
 if not D.GiverAllowed('U',id,context.faction)then return end
 local source={kind='U',id=id}
 local shown=0
 for rawID in ids:gmatch('%d+')do
  local questID=tonumber(rawID)
  local quest=D.Quest(questID,true)
  local state=quest and offeredBy(quest,'U',id)and M.OfferState(quest,context)
  if state=='available'or state=='trivial'then
   local r,g,b=M.TitleColor(quest)
   tooltip:AddLine(M.TitleWithLevel(quest),r,g,b,true)
   M.AppendOffer(tooltip,D.Quest(questID),source,shown==0,state)
   shown=shown+1
   if shown>=budget then break end
  end
 end
 if shown>0 then tooltip:Show()end
end
local function worldObjectName(tooltip)
 if not WorldFrame then return end
 local owner=tooltip:GetOwner()
 local focus=GetMouseFocus and GetMouseFocus()
 if owner~=WorldFrame and not ((owner==UIParent or not owner)and focus==WorldFrame)then return end
 if (focus and focus~=WorldFrame)or tooltip:GetUnit()or tooltip:GetItem()then return end
 local header=GameTooltipTextLeft1
 local name=header and header:GetText()
 if not name then return end
 if name:find('|',1,true)then name=name:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')end
 name=name:match('^%s*(.-)%s*$')
 if name~=''then return name:lower()end
end
local function worldObjectZone()
 local token=V.Token()
 local map=token and D.Map(token)
 if map and (not GetRealZoneText or GetRealZoneText()==map[3])then return token end
end
local function objectStartsHere(ref,token)
 return ref.role=='S'and ref.kind=='O'and ref.name~=''
  and (';'..ref.points):find(';'..token..',',1,true)
end
local function buildObjectOffers(token)
 local offers={}
 for raw in (D.Starters(token)or ''):gmatch('%d+')do
  local id=tonumber(raw)
  local quest=D.Quest(id)
  for _,ref in ipairs(quest and quest.refs or {})do
   if objectStartsHere(ref,token)then
    local name=ref.name:lower()
    local entry=offers[name]
    if entry==nil then entry={id=ref.id};offers[name]=entry end
    if entry and entry.id~=ref.id then offers[name]=false
    elseif entry and entry[#entry]~=id then entry[#entry+1]=id end
   end
  end
  coroutine.yield()
 end
 return offers
end
local function appendObjectOffers(tooltip,name,token)
 local ids=objectOffers and objectOffers[name]
 if settings.npcOffers==false or objectOfferZone~=token or not ids then return end
 if not M.complete then
  for _,id in ipairs(ids)do
   if not M.active[id]and not historyPaused then
    offerRequest={frame=tooltip,object=name,token=token}
    requestHistory();wake()
    break
   end
  end
  return
 end
 local context=M.EligibilityContext(settings)
 local count=0
 for _,id in ipairs(ids)do
  local quest=D.Quest(id)
  local state=quest and M.OfferState(quest,context)
  if state then
   tooltip:AddLine(M.TitleWithLevel(quest),M.TitleColor(quest))
   M.AppendOffer(tooltip,quest,nil,count==0,state)
   count=count+1
   if count==3 then break end
  end
 end
 if count>0 then tooltip:Show()end
end
local function appendActiveObjectGivers(tooltip,name,token,rows)
 local count=0
 for _,id in ipairs(M.order)do
  local quest=M.active[id]
  if quest.data and not quest.failed and M.QuestVisible(quest,settings)then
   local alreadyShown
   for _,detail in ipairs(rows or {})do
    if detail.quest==quest and select(2,M.Description(detail))then alreadyShown=true;break end
   end
   if not alreadyShown then
    for _,ref in ipairs(quest.data.refs)do
     if ref.name:lower()==name and objectStartsHere(ref,token)then
      tooltip:AddLine(M.TitleWithLevel(quest,quest.done),M.TitleColor(quest))
      M.AppendObjectiveProgress(tooltip,quest)
      M.AppendSummary(tooltip,quest)
      count=count+1
      break
     end
    end
   end
   if count==3 then break end
  end
 end
 if count>0 then tooltip:Show()end
end
local function itemStarter(starts,nativeID)
 local id,title
 if starts then id,title=starts:match('^(%d+)|(.*)$')end
 id=tonumber(id)or nativeID
 if not id or M.active[id]or M.complete and M.complete[id]then return end
 local known=D.Quest(id,true)
 local quest=known or title and {id=id,title=title}
 if quest and M.QuestVisible(quest,settings)
  and (not known or M.CharacterCanAccept(known,M.EligibilityContext(settings)))then return quest end
end
local function tooltipBagSlot(tooltip)
 local owner=tooltip==GameTooltip and tooltip:GetOwner()
 local name=owner and owner.GetName and owner:GetName()
 if not name then return end
 if name:match('^ContainerFrame%d+Item%d+$')then return owner:GetParent():GetID(),owner:GetID()end
 if name:match('^BankFrameItem%d+$')then return BANK_CONTAINER or -1,owner:GetID()end
end
local function appendBagItemQuests(tooltip,id,name,bag,slot)
 local rows=M.bagItems[id]
 local isQuest,nativeID
 if GetContainerItemQuestInfo then
  isQuest,nativeID=GetContainerItemQuestInfo(bag,slot)
  if type(nativeID)~='number'or nativeID<=0 then nativeID=nil end
 end
 local nativeQuest=nativeID and M.active[nativeID]
 local starter=itemStarter(D.ItemStarters(id),nativeID)
 local component=D.ComponentStarter(id)
 local assembled=component and itemStarter(component)
 if not(rows or nativeQuest or starter or assembled or isQuest==true or isQuest==1)then return end
 local seen,count={},0
 local function add(quest,line,label)
  if count==4 or seen[quest.id]or not quest.title or not M.QuestVisible(quest,settings)then return end
  seen[quest.id]=true;count=count+1
  local text=label..quest.title
  local progress=line and line.current and line.count and line.count>0 and line.current..'/'..line.count
  if progress then
   local r,g,b=M.ProgressColor(progress)
   M.AddTooltipRow(tooltip,text,progress,r,g,b,1,.83,.49,true)
  else tooltip:AddLine(text,1,.83,.49,true)end
  local chains=E.QuestChains
  if chains and L.ChainsEnabled()then
   local route,data,alternates=chains.ForQuest(quest.id)
   if route then chains.Append(tooltip,quest.id,route,data,alternates,false)end
  end
 end
 if rows then
  for _,detail in ipairs(rows)do add(detail.quest,detail.line,'Quest: ')end
 elseif name and (isQuest==true or isQuest==1)then
  -- The quest log identifies a required item by name if the data pack lacks its ID.
  for _,questID in ipairs(M.order)do
   local quest=M.active[questID]
   for _,line in ipairs(quest.lines)do
    if line.kind=='item'and line.name==name then add(quest,line,'Quest: ');break end
   end
  end
 end
 if nativeQuest then add(nativeQuest,nil,'Quest: ')end
 if starter then add(starter,nil,'Starts quest: ')end
 if assembled then add(assembled,nil,'Combine for quest: ')end
 if count>0 then tooltip:Show()end
end
local function appendTooltip(surface,tooltip,rows)
 if not tooltip or not D.selected then return end
 local id,starts,guid,canOffer
 if surface=='unit'then
  local _,unit=tooltip:GetUnit()
  guid=unit and UnitGUID(unit)
  id=M.NPCId(guid)
  rows=settings.npcTooltips~=false and id and M.units[id]
  canOffer=id and (not UnitCanAttack or not UnitCanAttack('player',unit))
 elseif surface=='item'then
  local name,link=tooltip:GetItem()
  id=link and tonumber(link:match('item:(%d+)'))
  local bag,slot=tooltipBagSlot(tooltip)
  if bag then
   if id then appendBagItemQuests(tooltip,id,name,bag,slot)end
   return
  end
  rows=id and M.items[id]
  starts=id and D.ItemStarters(id)
 end
 if not rows and not starts then
  if canOffer then giverOffers(tooltip,id,guid,3)end
  return
 end
 local count,lastQuest,lastRef=0,nil,nil
 for _,detail in ipairs(rows or {})do
  if (lastQuest~=detail.quest.id or lastRef~=detail.ref)and (surface~='object'or select(2,M.Description(detail)))then
   if lastQuest~=detail.quest.id then
    local r,g,b=M.TitleColor(detail.quest)
    tooltip:AddLine(M.TitleWithLevel(detail.quest,detail.style=='turnin'),r,g,b,true)
   end
   local chance
   if surface=='unit'and detail.ref.kind=='I'and detail.style=='objective'then
    chance=M.DropChance(D.DropRate(detail.ref,id))
   end
   M.AppendObjective(tooltip,detail,chance)
   if detail.style=='turnin'and lastQuest~=detail.quest.id then M.AppendObjectiveProgress(tooltip,detail.quest)end
   lastQuest,lastRef=detail.quest.id,detail.ref;count=count+1
   if count>=4 then break end
  end
 end
 local starter=starts and count<4 and itemStarter(starts)
 if starter then
  local r,g,b=M.TitleColor(starter)
  tooltip:AddLine(M.TitleWithLevel(starter),r,g,b,true)
  tooltip:AddLine('Starts a quest',.85,.93,1,true)
  M.AppendOffer(tooltip,starter,nil,true)
 end
 if canOffer then giverOffers(tooltip,id,guid,math.min(3,4-count))end
 tooltip:Show()
end
local function appendWorldObject(tooltip)
 if not active or not D.selected then return end
 local name=worldObjectName(tooltip)
 local token=name and worldObjectZone()
 if not token then return end
 if settings.npcTooltips~=false then
  local objects=M.objects[token]
  local rows=objects and objects[name]
  if rows then appendTooltip('object',tooltip,rows)end
  if objectOfferZone~=token or objectOffers[name]~=false then appendActiveObjectGivers(tooltip,name,token,rows)end
 end
 if settings.npcOffers==false then return end
 if objectOfferZone==token then appendObjectOffers(tooltip,name,token)
 else
  objectOfferRequest={frame=tooltip,name=name,token=token}
  redraw(false)
 end
end
local function settleObjectOffers()
 local request=objectOfferRequest
 if not request then return end
 local token=request.token
 if shown(request.frame)and worldObjectZone()==token and settings.npcOffers~=false
    and worldObjectName(request.frame)==request.name then
  if objectOfferZone~=token then
   local index=buildObjectOffers(token)
   objectOfferZone,objectOffers=token,index
  end
  request=objectOfferRequest
  if request and request.token==token then
   objectOfferRequest=nil
   if shown(request.frame)and worldObjectZone()==token and worldObjectName(request.frame)==request.name then
    appendObjectOffers(request.frame,request.name,token)
   end
  end
 elseif objectOfferRequest==request then
  objectOfferRequest=nil
 end
end
local function settleTooltip()
 local request=tooltipRequest;tooltipRequest=nil
 if not request then return end
 local frame,mode=request.frame,request.mode
 if request.generation and E.TooltipGeneration(frame)~=request.generation then return end
 if mode=='object'then
  if shown(frame)and request.link==worldObjectName(frame)then appendWorldObject(frame)end
  return
 end
 local _,link
 if mode=='item'then _,link=frame:GetItem()else _,link=frame:GetUnit()end
 if shown(frame)and link and request.link==link then appendTooltip(mode,frame)end
end
local function readSnapshot(yield)
 local previous=M.active
 if M.Snapshot(yield,settings)then completedRequested=nil;M.complete=nil end
 if completionEnabled then
  if completionBaseline then
   for _,id in ipairs(M.order)do
    local before,row=previous[id],M.active[id]
    if before and not before.done and row.done and row.title then
     B.Show('quest','Quest complete',row.title,nil,id)
    end
   end
  end
  completionBaseline=true
 end
 if next(observedOffers)then
  local changed=not sameKeys(previous,M.active)
  if not changed then
   for id,row in pairs(M.active)do
    local old=previous[id]
    if row.done~=old.done or row.failed~=old.failed then changed=true;break end
   end
  end
  if changed then observedOffers={};V.ClearNativeMini()end
 end
 watchBags()
 combatSnapshotDirty=nil
end
local function noYield()end
local function buildMini(token,tracked,showOffers,reuseTracking)
 local mode=L.MapClustering(settings,'minimap')
 local questPins=settings.minimap~=false and #M.order>0
 local staticSpawns=mode==3 and settings.miniExpandSpawns~=false
 local spawns=(questPins or showOffers)and localSpawns(token,mode,staticSpawns,nil,true)
 local city=(questPins or showOffers)and D.CityProjection(token)
 if city then city.spawns=localSpawns(city.token,mode,staticSpawns,nil,true)end
 local buckets={}
 local starterGivers=settings.minimap~=false and collectDungeonMarkers(buckets,token,nil,false,city)
 if questPins then activePoints(buckets,token,coroutine.yield,nil,mode,spawns,nil,city,staticSpawns)end
 if showOffers then
  requestHistory()
  starters(token,buckets,coroutine.yield,mode,spawns,false,city,starterGivers)
 end
 if tracked then
  if not reuseTracking then T.Collect(buckets,token,settings,mode,coroutine.yield)
  elseif miniToken==token then
   -- The quest log does not change rare, profession or search locations.
   for _,entry in ipairs(miniPoints)do
    if entry.tracking and entry.symbol~='coins'then buckets[entry.key]=entry end
   end
   T.CollectCoins(buckets,token,settings,mode,coroutine.yield)
  end
 end
 local entries=V.Sorted(buckets,true)
 local guideTargets,focusedGuideTargets
 if questPins then guideTargets,focusedGuideTargets=V.MiniGuideTargets(entries,coroutine.yield,R.focus)end
 if staticSpawns and questPins then entries=V.FixedSpawnPins(entries,token,coroutine.yield)end
 entries.guideTargets=guideTargets
 entries.focusedGuideTargets=focusedGuideTargets
 if openMini()and V.PlayerPosition(token)then
  miniPoints,miniToken,miniRemote=entries,token,nil
  V.PaintMini(miniPoints,miniToken,L.MapPinScale(settings,'minimap'),mode)
 end
end
local function prepareCombatMini(token)
 if combatSnapshotDirty then readSnapshot(noYield)end
 updateDungeonMarkers()
 buildMini(token,tracking(),miniOffers(),true)
end
local function restoreOutdoorTerrain(token)
 if not openMini()then return end
 local area=GetCurrentMapAreaID and GetCurrentMapAreaID()
 local floor=GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel()or 0
 local zone=GetRealZoneText and GetRealZoneText()
 local tried={}
 local candidates=D.OutdoorZones(area)
 if token and floor==0 and not candidates then
  if V.PlayerZoneMatches(token)then return end
  tried[token]=true
 end
 local function tryMap(parent)
  if not parent or tried[parent]or not V.PlayerZoneMatches(parent)then return end
  tried[parent]=true
  if selectQuestZone(parent)then
   local x=V.PlayerPosition(parent)
   if x then return parent,x end
  end
 end
 -- Keep the last outdoor chart when the entrance can belong to several zones.
 local parent,x=tryMap(miniToken or badgeZoneToken)
 if parent then return parent,x end
 candidates=candidates or D.OutdoorZones(token)
 for candidate in (candidates or ''):gmatch('[^,]+')do
  parent,x=tryMap(candidate)
  if parent then return parent,x end
 end
 for candidate in (D.OutdoorZones(zone)or ''):gmatch('[^,]+')do
  parent,x=tryMap(candidate)
  if parent then return parent,x end
 end
end
local function prepare()
 if not D.Use(provider)then
  tooltipRequest=nil
  partyCatalogue=nil;party.Refresh()
  if openWorld()and settings.worldMap~=false then
   local name,_,difficulty=R.DungeonContext()
   V.ShowDungeonMap(name,{}, {unavailable='Quest index unavailable',difficulty=difficulty},true)
   if name then V.ShowWorldControls(nil,false,true,false,true,false)else V.HideWorld()end
  end
  return
 end
 coroutine.yield()
 if snapshotDirty then
  snapshotDirty=false;buildingSnapshot=true
  readSnapshot(coroutine.yield)
  buildingSnapshot=nil;readAt=GetTime()
 end
 displayFocus()
 settleFocus()
 settleTooltip()
 settleObjectOffers()
 updateDungeonMarkers()
 local token=V.Token()
 if nativeOfferRequest then
  if nativeOfferRequest==token then
   local index=buildNativeOffers(token)
   if token==V.Token()then nativeOfferZone,nativeOffers=token,index end
  end
  nativeOfferRequest=nil
 end
 local tracked=tracking()
 if tracksCoins()and not M.complete and (openMini()or openWorld())then requestHistory()end
 local showMiniOffers=miniOffers()
 local localWork=openMini()and (tracked or showMiniOffers or settings.minimap~=false and (#M.order>0 or next(starts)))
 local position
 if not onTaxi()and (localWork or (wantsBadges()and #M.order>0)or L.searchPending)then
  position=V.PlayerPosition(token)
  if not position and not shown(WorldMapFrame)and not positionAttempt and SetMapToCurrentZone then
   -- The native current-zone reset can select a dungeon chart while outdoors.
   positionAttempt,settingMiniMap=true,true
   SetMapToCurrentZone();token=V.Token()
   position=V.PlayerPosition(token)
   if not position then token,position=restoreOutdoorTerrain(token)end
   settingMiniMap=nil
  end
  if position then badgeZoneToken=token end
 end
 if L.searchPending then
  L.searchPending=nil
  local _,mapToken,overview=V.WorldScope()
  if L.TrackingEnabled(settings,'search')then T.OpenSearch(not overview and mapToken or badgeZoneToken)end
 end
 if localWork then
  if V.InitMini()then
   if position then
    buildMini(token,tracked,showMiniOffers)
   else miniPoints,miniToken,miniRemote={},nil,nil;V.HideMini()end
  end
 else miniPoints,miniToken,miniRemote={},nil,nil;V.HideMini()end
 local scope,mapToken,overview=V.WorldScope()
 if not openWorld()then V.HideWorld();return end
 local controlsEnabled=settings.worldMap~=false
 local instance,offers,instanceStatus
 if controlsEnabled then instance,offers,instanceStatus=dungeonQuests()end
 if not openWorld()then return end
 local currentScope=V.WorldScope()
 -- Two instances can both have a nil outdoor scope. Don't paint the old
 -- dungeon if the map changed while the catalogue yielded between shards.
 if scope~=currentScope or controlsEnabled and instance~=R.DungeonContext()then redraw(false);return end
 lastWorldScope=scope
 partyCatalogue=instanceStatus and instanceStatus.partyIDs and {name=instance,ids=instanceStatus.partyIDs}or nil
 party.Refresh()
 V.ShowDungeonMap(instance,offers,instanceStatus,controlsEnabled)
 if not scope then
  V.HideWorldPins()
  if instance then V.ShowWorldControls(R.focus,settings.trackedOnly,true,true,controlsEnabled,false)
  elseif not controlsEnabled then V.HideWorld()end
  return
 end
 local hidden=not controlsEnabled or pinsHidden(scope)
 if hidden and (overview or not tracked)then
  V.ShowWorldControls(R.focus,settings.trackedOnly,true,false,controlsEnabled);return
 end
 local mode=not overview and L.MapClustering(settings)or 3
 local staticSpawns=not hidden and not overview and mode==3 and settings.miniExpandSpawns~=false
 local spawns=not hidden and not overview and localSpawns(mapToken,mode,staticSpawns,R.focus)
 local city=not hidden and not overview and D.CityProjection(mapToken)
 if city then city.spawns=localSpawns(city.token,mode,staticSpawns,R.focus)end
 local buckets={}
 local starterGivers=not hidden and collectDungeonMarkers(buckets,mapToken,overview,true,city,logFocus and R.focus)
 if not hidden then activePoints(buckets,mapToken,coroutine.yield,overview,mode,spawns,not overview,city,staticSpawns)end
 local showOffers=not hidden and not R.focus and L.MapOffers(settings)
  and (not overview or settings.overviewOfferClusters==true)
 if showOffers then
  requestHistory()
  if not overview then starters(mapToken,buckets,coroutine.yield,mode,spawns,true,city,starterGivers)end
 end
 if not overview and tracked then T.Collect(buckets,mapToken,settings,mode,coroutine.yield)end
 if openWorld()and scope==V.WorldScope()then
  local entries=V.Sorted(buckets,staticSpawns)
  if staticSpawns then entries=V.FixedSpawnPins(entries,mapToken,coroutine.yield,true)end
  local function paint()
   V.PaintWorld(entries,R.focus,settings.trackedOnly,coroutine.yield,L.MapPinScale(settings),mode,hidden,controlsEnabled,logFocus)
  end
  if overview and showOffers and M.complete then
   local cache=currentOverviewOffers()
   if not (cache and cache.scopes[scope])and scope==V.WorldScope()then
    -- Draw active quests before a cold overview loads the offer shards.
    paint()
   end
   if not openWorld()or scope~=V.WorldScope()then return end
   entries.offerSummaries=summarizeOffers(scope,mapToken,overview,coroutine.yield)
  end
  if scope==V.WorldScope()then paint()end
 end
end
function R.Tick(_,elapsed)
 if not active then driver:SetScript('OnUpdate',nil);return end
 local combat=InCombatLockdown()
 local ready=not changedAt or GetTime()-changedAt>=.08
 if not combat then
  if offerRequest and not completedRequested and not historyDue then
   requestHistory()
   if historyPaused then offerRequest=nil end
  end
  if historyDue and GetTime()>=historyDue then
   historyDue=nil
   if offerRequest then requestHistory()end
   if openWorld()or miniOffers()or tracksCoins()and openMini()then dirty=true end
  end
  if not job and dirty and ready then
   dirty=false;job=coroutine.create(prepare)
  end
 elseif not job and ready then
  if combatMiniDirty and not combatMiniDeferred then
   local token=D.selected and settings.minimap~=false and openMini()and V.Token()
   if token and V.PlayerPosition(token)and V.InitMini()then
    combatMiniDirty=nil
    combatMiniJob=true
    job=coroutine.create(function()prepareCombatMini(token)end)
   else combatMiniDeferred=true end
  end
  if not job and combatSnapshotDirty and wantsBackgroundSnapshot()then readSnapshot(noYield)end
 end
 if job then
  local clock=debugprofilestop
  local start=clock and clock()
  local steps=0
  while job do
   local running=job
   local ok,message=coroutine.resume(running)
   if not ok then
    buildingSnapshot=nil;job=nil
    if not combatMiniJob then dirty=false;tooltipRequest=nil;V.Hide()end
    E.Print('Questing could not update: '..tostring(message))
    break
   end
   if coroutine.status(running)=='dead'and job==running then job=nil end
   steps=steps+1
   if steps>=12 or (clock and clock()-start>=.8)then break end
  end
  if not job then combatMiniJob=nil end
 end
 local miniOpen=miniToken and openMini()
 local localMini=miniOpen and miniToken==V.Token()
 if localMini then miniRemote=nil
 elseif miniOpen then hideRemoteMini()end
 if localMini and (#miniPoints>0 or miniOffers()and V.HasNativeMiniTooltip())then
  miniElapsed=(miniElapsed or 0)+elapsed
  if miniElapsed>=.125 or V.MiniZoomChanged()then
   miniElapsed=0
   V.PaintMini(miniPoints,miniToken,L.MapPinScale(settings,'minimap'),L.MapClustering(settings,'minimap'))
  else
   -- Reposition visible pins between the slower culling and ranking passes.
   V.MoveMini(miniToken)
  end
 else
  if not miniRemote then V.HideMini()end
  if not job and not historyDue
     and (not combatMiniDirty or combatMiniDeferred or not combat or not openMini())
     and (not combat or not combatSnapshotDirty or not wantsBackgroundSnapshot())
     and (not dirty or combat or not updateNeeded())then driver:SetScript('OnUpdate',nil)end
 end
end
function R.NameplateContext()
 if not active or not wantsBadges()then return end
 local ids,names=M.badges,badgeZoneToken and M.zoneBadges[badgeZoneToken]
 local rares,rareNames=T.RareContext(badgeZoneToken,settings)
 if rares then
  local cached=nameplateCache
  if cached.quests~=ids or cached.names~=names or cached.rares~=rares then
   local mergedIDs,mergedNames={},{}
   for key,value in pairs(rares)do mergedIDs[key]=value end
   for key,value in pairs(ids)do mergedIDs[key]=value end
   for key,value in pairs(rareNames)do mergedNames[key]=value end
   if names then for key,value in pairs(names)do mergedNames[key]=value end end
   cached.quests,cached.names,cached.rares=ids,names,rares
   cached.ids,cached.zoneNames=mergedIDs,mergedNames
  end
  ids,names=cached.ids,cached.zoneNames
 end
 if next(ids)then return ids,names,L.PinSize(14,settings.nameplateScale),M.namedBadges end
end
function R.ToggleFocusMode()
 if R.focus then R.focus,pendingFocus,logFocus=nil,nil,nil
 else settings.trackedOnly=not settings.trackedOnly end
 V.ClearWorldCache();redraw(true)
end
function R.ToggleMapPins()
 if not active or settings.worldMap==false or not openWorld()then return end
 local scope=V.WorldScope()
 if not scope then return end
 if type(settings.hiddenMaps)~='table'then settings.hiddenMaps={}end
 local hidden=not pinsHidden(scope)
 if logFocus then logFocus.reveal,logFocus.flash=nil,nil end
 settings.hiddenMaps[scope]=hidden or nil
 cancelJob()
 local tracked=tracking()
 if not tracked then V.HideWorldPins()end
 V.ShowWorldControls(R.focus,settings.trackedOnly,hidden,tracked)
 replayCombatWorld(scope);redraw(false)
end
function R.Focus(id,travel,token,fromLog)
 if not active or not id or L.IsIgnored(id,settings,provider)or InCombatLockdown()then return end
 R.focus=(travel or R.focus~=id)and id or nil
 pendingFocus=travel and {id=id,token=token}or nil
 logFocus=fromLog and {id=id,reveal=true,flash=true}or nil
 if fromLog then snapshotDirty=true end
 V.ClearWorldCache();redraw(true)
end
function R.RefreshIgnoreList()
 if not active then return end
 if L.IsIgnored(R.focus,settings,provider)then R.focus,pendingFocus,logFocus=nil,nil,nil end
 objectOfferZone,objectOffers,objectOfferRequest=nil,nil,nil
 overviewOffers=nil
 snapshotDirty=true;changedAt=GetTime()
 if InCombatLockdown()then combatSnapshotDirty,combatMiniDirty=true,true end
 V.ClearWorldCache();redraw(true)
end
function R.OpenDungeon(map)
 if not active or not openWorld()or InCombatLockdown()or not SetMapByID then return end
 dungeonSelection=map
 if SetMapToCurrentZone and D.SameInstance(playerInstance(),map[2])then
  SetMapToCurrentZone()
 else SetMapByID(map[1])end
 if SetDungeonMapLevel and GetNumDungeonMapLevels and GetCurrentMapDungeonLevel
    and (GetNumDungeonMapLevels()or 0)>0 and (GetCurrentMapDungeonLevel()or 0)==0
    and not (DungeonUsesTerrainMap and DungeonUsesTerrainMap())then SetDungeonMapLevel(1)end
 redraw(true)
end
function R.IsDungeonStartTracked(id)return starterIDs[id]==true end
function R.IsDungeonTurnInTracked(id)return turnInIDs[id]==true end
function R.ClearDungeonMarker(entry)
 if not active or not entry then return end
 local style=entry.trackedStyle or entry.style
 local turnIn=style=='trackedTurnIn'
 if not turnIn and style~='trackedStart'then return end
 local ids,records=starterIDs,starts
 if turnIn then ids,records=turnInIDs,turnIns end
 local title,count=nil,0
 local function clear(detail)
  if not detail or detail.style~=style or not ids[detail.quest.id]then return end
  local id=detail.quest.id
  ids[id],records[id]=nil,nil
  title,count=detail.quest.title,count+1
 end
 if entry.trackedDetails then for _,detail in pairs(entry.trackedDetails)do clear(detail)end
 elseif entry.members then for _,detail in pairs(entry.members)do clear(detail)end
 else clear(entry.firstQuest)end
 if count==0 then return end
 if not turnIn then overviewOffers=nil end
 if InCombatLockdown()then
  if not combatMiniDirty then changedAt=GetTime()end
  combatMiniDirty=true
 elseif openWorld()then
  V.DungeonStarterNotice(count==1 and title or ('%d quests'):format(count),false,nil,turnIn)
 end
 redraw(false)
 return true
end
function R.ToggleDungeonMarker(offer)
 if not active or not openWorld()or InCombatLockdown()or not offer or offer.mapHidden then return end
 local prerequisite=offer.prerequisiteStarter
 if prerequisite then offer=prerequisite end
 local id=offer.quest.id
 local status=dungeonQuestStatus(id)
 if offer.status=='ready'and status=='ready'then
  if not offer.finish then V.DungeonStarterNotice(offer.quest.title,nil,nil,true);return end
  local added=not turnInIDs[id]
  turnInIDs[id],turnIns[id]=added or nil,added and offer.finish or nil
  V.DungeonStarterNotice(offer.quest.title,added,nil,true)
  redraw(false)
  return true
 end
 if offer.status~='notStarted'or status then return end
 if not offer.point then
  V.DungeonStarterNotice(offer.quest.title,nil,offer.event and offer.event.instance)
  return
 end
 local added=prerequisite~=nil or not starterIDs[id]
 starterIDs[id],starts[id]=added or nil,added and offer or nil
 overviewOffers=nil
 if prerequisite then
  R.focus,pendingFocus,logFocus=nil,nil,nil
  dungeonSelection=nil
  V.ClearWorldCache()
  selectQuestZone(offer.point.token)
 end
 V.DungeonStarterNotice(offer.quest.title,added)
 redraw(false)
 return true
end
function R.OpenStarterZone(token)
 if active and token and openWorld()and not InCombatLockdown()then selectQuestZone(token)end
end
function R.Wake(surface,tooltip)
 if not active then return end
 if surface=='tracking'then
  watchBags()
  if not tracksCoins()then T.ClearCoins()end
  if InCombatLockdown()then combatMiniDirty=true end
 end
 if tooltip then
  if surface=='unit'and D.selected and InCombatLockdown()then
   -- Read the quest log without expanding headers, loading shards, or touching map pins.
   if combatSnapshotDirty and settings.npcTooltips~=false then readSnapshot(noYield)end
   if tooltipRequest and tooltipRequest.frame==tooltip then tooltipRequest=nil end
   appendTooltip(surface,tooltip)
   return
  end
  local link
  if surface=='object'then
   link=worldObjectName(tooltip)
   if not link then return end
   if not snapshotDirty and D.selected and not job then appendWorldObject(tooltip);return end
  else
   if not snapshotDirty and D.selected and not job then appendTooltip(surface,tooltip);return end
   if surface=='item'then link=select(2,tooltip:GetItem())else link=select(2,tooltip:GetUnit())end
  end
  if link then tooltipRequest={mode=surface,frame=tooltip,link=link,
   generation=E.TooltipGeneration and E.TooltipGeneration(tooltip)}end
 end
 if surface=='log' and L.ChainsEnabled()and E.QuestChains and E.QuestChains.Available()then requestHistory()end
 if surface~='log' or shown(WorldMapFrame)then redraw(false)end
end
local function install()
 if hooks then return end
 hooks=true
 if GameTooltip then GameTooltip:HookScript('OnShow',function(tooltip)
  R.Wake('object',tooltip)
  if active and miniOffers()and V.HasNativeMiniTooltip()then miniElapsed=.125;wake()end
 end)end
 if WorldMapFrame then
  WorldMapFrame:HookScript('OnShow',function()
   if not active then return end
   -- The native OnShow has already run SetMapToCurrentZone.
   if settings.worldMap~=false then V.ShowDungeonLevels(true)end
   if InCombatLockdown()then replayCombatWorld(V.WorldScope())end
   redraw(false)
  end)
  WorldMapFrame:HookScript('OnHide',function()
   if not active then return end
   V.ShowDungeonLevels(false)
   V.CloseDungeonDetails()
   V.HideWorld();lastWorldScope=nil
   cancelJob()
   dungeonSelection=nil
   partyCatalogue=nil;party.Refresh()
   if logFocus then logFocus.flash=nil end
   pendingFocus=nil;positionAttempt=nil;miniElapsed=.125;redraw(false)
  end)
  local function mapLayoutChanged()
   if active then
    V.RefreshDungeonLayout()
    if InCombatLockdown()then replayCombatWorld(V.WorldScope())end
    redraw(false)
   end
  end
  WorldMapFrame:HookScript('OnSizeChanged',mapLayoutChanged)
  for _,method in ipairs({'WorldMap_ToggleSizeUp','WorldMapFrame_SetMiniMode'})do
   if hooksecurefunc and type(_G[method])=='function'then hooksecurefunc(method,mapLayoutChanged)end
  end
  if hooksecurefunc and WorldMapLevelDropDown_Update then
   hooksecurefunc('WorldMapLevelDropDown_Update',function()
    if active and settings.worldMap~=false and shown(WorldMapFrame)then V.ShowDungeonLevels(true)end
   end)
  end
 end
 if Minimap then
  Minimap:HookScript('OnHide',function()if active then V.HideMini()end end)
  Minimap:HookScript('OnShow',function()
   if active then positionAttempt=nil;miniElapsed=.125;redraw(false)end
  end)
 end
 if QuestLogFrameShowMapButton then
  QuestLogFrameShowMapButton:HookScript('OnClick',function()
   if active and settings.logAction~=false and settings.worldMap~=false and openWorld()and not InCombatLockdown()then
    local index=(QuestLogFrame and QuestLogFrame.selectedIndex)or GetQuestLogSelection()
    local id=index and index>0 and select(9,GetQuestLogTitle(index))
    if id and id>0 then R.Focus(id,true,nil,true)end
   end
  end)
 end
end
function R.ApplySettings(enabled,nextProvider)
 overviewOffers=nil
 if not enabled then
  active=false;driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil)
  completionEnabled=nil;resetCompletionNotice()
  job,dirty,snapshotDirty,pendingFocus,tooltipRequest=nil,nil,nil,nil,nil
  combatSnapshotDirty=nil
  combatMiniDirty,combatMiniJob,combatMiniDeferred=nil,nil,nil
  offerRequest=nil
  miniToken,miniPoints,miniRemote=nil,{},nil;buildingSnapshot=nil;historyDue=nil
  badgeZoneToken=nil
  nameplateCache={}
  objectOfferZone,objectOffers,objectOfferRequest=nil,nil,nil
  nativeOfferZone,nativeOffers,nativeOfferRequest=nil,nil,nil
  observedOffers={}
  dungeonSelection=nil;starts,starterIDs,turnIns,turnInIDs={},{},{},{}
  partyCatalogue=nil;party.Apply(false)
  R.focus,logFocus=nil,nil;T.ClearSearch();T.ClearCoins();V.Release();M.Clear();D.Clear()
  return
 end
 local fresh=not active or provider~=nextProvider
 local nextSettings=E.Settings('questing')
 local nextCompletion=nextSettings.completionNotice~=false
 if fresh or settings~=nextSettings or completionEnabled~=nextCompletion then resetCompletionNotice()end
 completionEnabled=nextCompletion
 if completionEnabled then B.Warm()end
 active,provider,settings=true,nextProvider,nextSettings
 if type(settings.dungeonStarters)~='table'then settings.dungeonStarters={}end
 if type(settings.dungeonStarters[provider])~='table'then settings.dungeonStarters[provider]={}end
 starterIDs=settings.dungeonStarters[provider]
 if type(settings.dungeonTurnIns)~='table'then settings.dungeonTurnIns={}end
 if type(settings.dungeonTurnIns[provider])~='table'then settings.dungeonTurnIns[provider]={}end
 turnInIDs=settings.dungeonTurnIns[provider]
 if settings.worldMap==false then V.ShowDungeonLevels(false);V.CloseDungeonDetails()end
 if fresh then
  completedRequested,historyPaused,historyAt,historyDue,positionAttempt,lastWorldScope=nil,nil,nil,nil,nil,nil
  R.focus,pendingFocus,logFocus=nil,nil,nil
  offerRequest=nil
  badgeZoneToken=nil
  objectOfferZone,objectOffers,objectOfferRequest=nil,nil,nil
  nativeOfferZone,nativeOffers,nativeOfferRequest=nil,nil,nil
  observedOffers={}
  dungeonSelection=nil;starts,turnIns={},{}
  partyCatalogue=nil
  T.ClearSearch();T.ClearCoins();V.Release();M.Clear();D.Clear()
 end
 if not tracksCoins()then T.ClearCoins()end
 install()
 for _,name in ipairs(events)do driver:RegisterEvent(name)end
 watchBags()
 snapshotDirty,combatSnapshotDirty=true,true
 combatMiniDirty,combatMiniJob,combatMiniDeferred=nil,nil,nil
 job=nil;buildingSnapshot=nil
 V.ClearWorldCache();V.Hide();miniPoints,miniToken,miniRemote={},nil,nil
 party.Apply(settings.dungeonPartySharing==true)
 party.Refresh()
 redraw(false)
end
driver:SetScript('OnEvent',function(_,event)
 if not active then return end
 if event=='QUEST_QUERY_COMPLETE'then
  overviewOffers=nil
  driver:UnregisterEvent(event);M.ReadCompleted()
  local offer=offerRequest;offerRequest=nil
  if offer and M.complete and shown(offer.frame)then
   if offer.object then
    if worldObjectZone()==offer.token and worldObjectName(offer.frame)==offer.object then
     appendObjectOffers(offer.frame,offer.object,offer.token)
    end
   else
    local _,unit=offer.frame:GetUnit()
    if unit and UnitGUID(unit)==offer.guid then giverOffers(offer.frame,offer.id,offer.guid,offer.budget)end
   end
  end
  redraw(false)
 elseif event=='PLAYER_REGEN_DISABLED'then
  party.Refresh()
  if job then cancelJob();dirty=true end
  if openWorld()then replayCombatWorld(V.WorldScope())end
  combatSnapshotDirty,combatMiniDirty=snapshotDirty,snapshotDirty
 elseif event=='PLAYER_REGEN_ENABLED'then
  if combatMiniJob then cancelJob()end
  combatMiniDirty=nil;redraw(false)
 elseif event=='GOSSIP_SHOW'or event=='QUEST_GREETING'or event=='QUEST_DETAIL'then observeOffers(event)
 elseif event=='PLAYER_LEVEL_UP'or event=='SKILL_LINES_CHANGED'then
  overviewOffers=nil
  if next(observedOffers)then observedOffers={};V.ClearNativeMini()end
  redraw(false)
 elseif event=='QUEST_LOG_UPDATE'or event=='QUEST_WATCH_UPDATE'or event=='QUEST_ACCEPTED'then snapshot()
 elseif event=='BAG_UPDATE'then
  if M.ComponentStockChanged()then
   snapshotDirty=true
   if InCombatLockdown()then
    if not combatMiniDirty then changedAt=GetTime()end
    combatSnapshotDirty,combatMiniDirty=true,true
   end
   redraw(false)
  elseif tracksCoins()then
   changedAt=GetTime()
   if InCombatLockdown()then combatMiniDirty=true end
   redraw(false)
  end
 elseif event=='WORLD_MAP_UPDATE'then worldChanged()
 elseif event=='MINIMAP_UPDATE_ZOOM'then miniElapsed=.125
 elseif event=='MINIMAP_UPDATE_TRACKING'then V.ClearNativeMini();miniElapsed=.125
 elseif event=='PLAYER_CONTROL_LOST'then
  if onTaxi()then V.HideMini()end
 elseif event=='PLAYER_CONTROL_GAINED'then
  positionAttempt=nil;miniElapsed=.125;redraw(false)
 elseif (event=='ZONE_CHANGED'or event=='MINIMAP_ZONE_CHANGED')and V.PlayerZoneMatches(miniToken)then
  local token=V.Token()
  if openMini()and not shown(WorldMapFrame)and not V.PlayerPosition(miniToken)then
   positionAttempt=nil;redraw(false)
  elseif miniToken~=token then hideRemoteMini()
  elseif miniRemote then wake()end
  miniElapsed=.125
 elseif event=='PLAYER_ENTERING_WORLD'or event=='ZONE_CHANGED_NEW_AREA'or event=='ZONE_CHANGED'or event=='MINIMAP_ZONE_CHANGED'then
  local entering=event=='PLAYER_ENTERING_WORLD'
  if entering then partyCatalogue=nil end
  party.Refresh(entering)
  if entering or not V.PlayerZoneMatches(badgeZoneToken)then badgeZoneToken=nil end
  positionAttempt,miniToken,miniRemote=nil,nil,nil;V.HideMini()
  -- Flight can change the player's zone without changing the open map.
  if entering then lastWorldScope=nil;redraw(true);if InCombatLockdown()then replayCombatWorld(V.WorldScope())end
  elseif openWorld()and V.WorldScope()~=lastWorldScope then worldChanged()
  elseif not onTaxi()then redraw(false)end
 else redraw(false)end
end)
end
