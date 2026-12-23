-- Run from src with the Lua 5.1 runner.
local function noop()end
local now,wire,sent=0,{},{}
local clients={}
local fixtures={Uldaman={},['Scarlet Monastery']={2001,2002}}
for id=1001,1033 do fixtures.Uldaman[#fixtures.Uldaman+1]=id end
local function capture(client,kind,message,tag,channel,sender)
 for _,frame in ipairs(client.frames)do
  local handler=frame.events[kind]and frame.scripts.OnEvent
  if handler then handler(frame,kind,tag,message,channel,sender)end
 end
end
local function deliver(client,message,sender,channel,tag)
 capture(client,'CHAT_MSG_ADDON',message,tag or 'StormUIQuest',channel or 'PARTY',sender)
end
local function client(name,realm,missing,modern)
 local c={name=name,realm=realm or 'Home Realm',guid='Player-'..#clients,frames={},roster={},
  map='Uldaman',log={},settings={completionNotice=false,nameplateIcons=false,minimap=false},visible=true}
 clients[#clients+1]=c
 local env=setmetatable({},{__index=_G});env._G=env;c.env=env
 function env.CreateFrame()
  local f={scripts={},events={}}
  function f:SetScript(event,handler)self.scripts[event]=handler end
  function f:HookScript(event,handler)self.scripts[event]=handler end
  function f:RegisterEvent(event)self.events[event]=true end
  function f:UnregisterEvent(event)self.events[event]=nil end
  function f:UnregisterAllEvents()self.events={}end
  c.frames[#c.frames+1]=f
  return f
 end
 env.WorldMapFrame=env.CreateFrame()
 function env.WorldMapFrame:IsVisible()return c.visible end
 function env.GetTime()return now end
 function env.InCombatLockdown()return c.combat==true end
 function env.GetNumRaidMembers()return c.raid and #c.roster+1 or 0 end
 function env.GetNumPartyMembers()return #c.roster end
 function env.GetRealmName()return c.realm end
 local function member(unit)
  if unit=='player'then return c end
  return c.roster[tonumber(unit:match('^party(%d)$'))]
 end
 function env.UnitName(unit)
  local p=member(unit)
  if p then return p.name,p.realm~=c.realm and p.realm or nil end
 end
 function env.UnitGUID(unit)
  local p=member(unit)
  return p and p.guid
 end
 function env.GetNumQuestLogEntries()return 0,0 end
 local function send(tag,message,channel,...)
  assert(select('#',...)==0 and channel=='PARTY'and tag=='StormUIQuest')
  assert(#message<=230 and (not c.sentAt or now-c.sentAt>=.25))
  c.sentAt=now
  local failure=c.sendError and c.sendError(message)
  if failure~=nil then return failure end
  local packet={from=c,tag=tag,message=message,channel=channel}
  sent[#sent+1]=packet
  if not c.drop then wire[#wire+1]=packet end
  if modern then return 0 end
 end
 if not missing then
  if modern then
   env.C_ChatInfo={RegisterAddonMessagePrefix=function(tag)c.registered=tag;return c.registrationResult or 0 end,
    SendAddonMessage=send}
  else env.SendAddonMessage=send end
 end
 function env.GetMapInfo()return c.map end
 function env.GetInstanceInfo()return c.inside,c.kind end
 local D={Use=function()return true end,Clear=noop,BrowsedDungeon=function(_,token)return token end,
  SameInstance=function(a,b)return a and a==b end,InstanceKey=function(value)return value:lower()end}
 local V={Hide=noop,HideMini=noop,HideWorldPins=noop,ShowWorldControls=noop,WorldScope=noop,CloseDungeonDetails=noop,
  ShowDungeonLevels=noop,Release=noop,ClearWorldCache=noop,Token=noop,ReplayWorld=noop,HasNativeMiniTooltip=noop}
 V.HideWorld=function()c.painted=nil end
 V.ShowDungeonMap=function(name)c.painted=name end
 V.DungeonPartyVisible=function(name)return c.painted==name end
 V.RefreshDungeonParty=function()c.changes=(c.changes or 0)+1 end
 local E={QuestData=D,QuestViews=V,QuestTracking={ClearSearch=noop,ClearCoins=noop,SearchVisible=noop},
  QuestingLoader={TrackingEnabled=noop,HasTracking=noop,MapPinScale=noop},ProgressBanners={Clear=noop},
  Settings=function()return c.settings end,Print=error}
 env.EpochModsStormscion=E
 for _,path in ipairs({'epoch-mods-quest-model.lua','epoch-mods-quest-runtime.lua'})do
  setfenv(assert(loadfile(path)),env)()
 end
 c.runtime,c.model=E.Questing,E.QuestModel
 function c.model.Snapshot()
  local active={}
  for id,row in pairs(c.log)do active[id]=row end
  c.model.active=active
  c.model.partyLogComplete=not c.incomplete
 end
 function c.runtime.DungeonQuests(name)return {},{partyIDs=fixtures[name]}end
 c.runtime.ApplySettings(true,'Standard')
 return c
end
local function setRoster(...)
 local group={...}
 for _,c in ipairs(clients)do c.roster={} end
 for _,c in ipairs(group)do
  for _,p in ipairs(group)do if p~=c then c.roster[#c.roster+1]=p end end
 end
 for _,c in ipairs(clients)do capture(c,'PARTY_MEMBERS_CHANGED')end
end
local function flush(hold)
 local pending=wire;wire={}
 for _,packet in ipairs(pending)do
  if not hold or not hold(packet)then
   for _,recipient in ipairs(packet.from.roster)do
    local sender=packet.from.name
    if recipient.realm~=packet.from.realm then sender=sender..'-'..packet.from.realm end
    deliver(recipient,packet.message,sender,packet.channel,packet.tag)
   end
  end
 end
end
local function advance(seconds,hold)
 for _=1,seconds*4 do
  now=now+.25
  for _,c in ipairs(clients)do
   for _,f in ipairs(c.frames)do
    local update=f.scripts.OnUpdate
    if update then update(f,.25)end
   end
  end
  flush(hold)
 end
end
local function report(client,name)
 for _,peer in ipairs(client.runtime.DungeonPartyStatus().peers)do
  if peer.name==name then return peer.rows end
 end
end
local function status(client)return client.runtime.DungeonPartyStatus()end
local function countData(first)
 local count=0
 for i=first or 1,#sent do if sent[i].message:find('^1|D|')then count=count+1 end end
 return count
end
local function packetFrom(client,kind)
 for i=#sent,1,-1 do
  if sent[i].from==client and sent[i].message:find('^1|'..kind..'|')then return sent[i].message end
 end
end

local alice=client('Alice')
local bob=client('Bob','Other Realm',false,true)
local guest=client('Guest')
setRoster(alice,bob,guest)
bob.log={
 [1001]={objectiveCount=1,lines={{name='Private quest objective',current=0,count=4}}},
 [1002]={done=true,title='Private title',lines={}},
 [1003]={objectiveCount=2,lines={{current=3,count=4}}},
 [1004]={objectiveCount=2,lines={{current=1,count=4},{done=true}}},
 [1005]={failed=true,done=false},
 [1006]={objectiveCount=1,lines={{done=true}}},
 [2001]={done=true},
 [999999]={done=true},
}
advance(1)
assert(#sent==0 and status(alice).state=='off')
alice.runtime.SetDungeonPartySharing(true)
bob.runtime.SetDungeonPartySharing(true)
advance(8)
assert(#sent>0 and countData()==0 and status(alice).state=='waiting')
for _,p in ipairs(sent)do assert(p.message:find('^1|H|%-|'),'initial consent must not disclose the viewed dungeon')end
assert(bob.registered=='StormUIQuest'and status(bob).state=='waiting','modern registration enum 0 is success')
guest.map='Scarlet Monastery'
guest.runtime.SetDungeonPartySharing(true)
capture(guest,'WORLD_MAP_UPDATE')
advance(8)
assert(countData()==0 and status(bob).state=='scope')
guest.map='Uldaman'
capture(guest,'WORLD_MAP_UPDATE')
guest.runtime.ApplySettings(true,'Epoch')
advance(8)
assert(countData()==0 and status(alice).state=='scope')
guest.runtime.ApplySettings(true,'Standard')
advance(9)
local rows=assert(report(alice,'Bob-otherrealm'))
assert(rows[1001].percent==0 and rows[1002].state=='r'and not rows[1002].percent)
assert(rows[1003].state=='a'and rows[1003].percent==nil and rows[1004].percent==63)
assert(rows[1006].state=='a'and rows[1006].percent==100)
assert(not rows[1005]and not rows[2001]and not rows[999999])
assert(status(alice).reported==2 and next(assert(report(alice,'Guest')))==nil)
for _,p in ipairs(sent)do
 assert(not p.message:find('Private',1,true)and not p.message:find('999999',1,true))
end

local data=assert(packetFrom(bob,'D'))
local hello=assert(packetFrom(bob,'H'))
local nonce,_,group=data:match('^1|D|([^|]+)|(%d+)|([^|]+)|')
local head='1|D|'..nonce..'|900000001|'..group..'|'
for _,source in ipairs({'Outsider','Alice','Bob-WrongRealm','Bob'})do
 deliver(alice,head..'1|1|1002:a45',source)
end
for _,channel in ipairs({'RAID','WHISPER','GUILD','INSTANCE_CHAT'})do
 deliver(alice,head..'1|1|1002:a45','Bob-Other Realm',channel)
end
deliver(alice,head..'1|1|1002:a45','Bob-Other Realm','PARTY','WrongPrefix')
for _,body in ipairs({'1|1|1002:a101','1|1|1002:a00','1|1|1002:r5','1|1|1002:a',
 '1|1|1002:a-1','1|1|01002:r','1|1|2001:r','1|1|1002:r,1002:a5','1|2|1002:r',
 '1|1|1002:r,','1|1|1001:r,,1002:r','1|1|1002:r\n','1|1|1002:r|hidden'})do
 deliver(alice,head..body,'Bob-Other Realm')
end
deliver(alice,head..'1|1|'..string.rep('x',240),'Bob-Other Realm')
assert(report(alice,'Bob-otherrealm')==rows)

-- Authenticated malformed/duplicate traffic can consume only the sender's allowance.
-- An ordinary quiet period restores it without replacing the established report.
for _=1,80 do deliver(alice,head..'1|1|1002:a5','Bob-Other Realm')end
assert(report(alice,'Bob-otherrealm')==rows)
local since=#sent+1
guest.runtime.SetDungeonPartySharing(false)
advance(1)
assert(status(guest).state=='off'and status(alice).reported==0 and status(bob).reported==0)
assert(countData(since)==0)
deliver(alice,hello,'Bob-Other Realm')
deliver(alice,data,'Bob-Other Realm')
assert(status(alice).reported==0)

setRoster(alice,bob)
advance(9)
assert(status(alice).reported==1 and report(alice,'Bob-otherrealm')[1002].state=='r')
local prior=report(alice,'Bob-otherrealm')
local saved=assert(packetFrom(bob,'D'))
bob.drop=true
for _=1,4 do
 advance(4)
 deliver(alice,saved,'Bob-Other Realm')
end
assert(prior and status(alice).reported==0)
bob.drop=false
advance(10)
assert(status(alice).reported==1,'peer should recover after a lost lease')

bob.incomplete=true
capture(bob,'QUEST_LOG_UPDATE')
advance(14)
assert(status(alice).reported==0,'an incomplete log must not confirm zero')
bob.incomplete=false
bob.log={}
for id=1001,1010 do bob.log[id]={done=true}end
capture(bob,'QUEST_LOG_UPDATE')
local firstPart,laterPart
local function pauseFragments(packet)
 if packet.from~=bob then return end
 local part=packet.message:match('^1|D|[^|]+|%d+|[^|]+|(%d)|2|')
 if part=='1'then firstPart=packet.message;return true end
 if part=='2'then laterPart=packet.message end
end
for _=1,20 do
 if laterPart then break end
 advance(.25,pauseFragments)
end
assert(firstPart and laterPart and status(alice).reported==0)
local freshHead=firstPart:match('^(1|D|[^|]+|%d+|[^|]+|1|2|)')
deliver(alice,freshHead..'1003:r,1004:r,1005:r,1006:r,1007:r,1008:r,1009:r,1010:r','Bob-Other Realm')
assert(status(alice).reported==0,'duplicate ID across chunks must invalidate the snapshot')
deliver(alice,firstPart,'Bob-Other Realm')
assert(status(alice).reported==0)
firstPart,laterPart=nil,nil
for _=1,24 do
 if laterPart then break end
 advance(.25,pauseFragments)
end
assert(firstPart and laterPart and status(alice).reported==0)
deliver(alice,firstPart,'Bob-Other Realm')
local assembled=assert(report(alice,'Bob-otherrealm'))
assert(assembled[1001]and assembled[1010]and not assembled[1011])
deliver(alice,laterPart,'Bob-Other Realm')
assert(report(alice,'Bob-otherrealm')==assembled)
bob.log={}
for _,id in ipairs(fixtures.Uldaman)do bob.log[id]={done=true}end
capture(bob,'QUEST_LOG_UPDATE')
advance(14)
assert(status(alice).reported==0,'an oversized local log must not be sent as a truncated snapshot')
bob.log={[1001]={done=true}}
capture(bob,'QUEST_LOG_UPDATE')
advance(6)
assert(status(alice).reported==1)

-- Live roster identity, map visibility, and group type gate every receive.
local oldReport=assert(packetFrom(bob,'D'))
bob.guid='Player-new'
deliver(alice,oldReport,'Bob-Other Realm')
assert(status(alice).reported==0)
advance(10)
assert(status(alice).reported==1)
capture(alice,'PARTY_MEMBERS_CHANGED')
assert(status(alice).reported==0)
advance(10)
assert(status(alice).reported==1)
alice.settings.dungeonPrepCollapsed=true
alice.runtime.RefreshDungeonParty()
assert(status(alice).state=='closed'and status(alice).reported==0)
advance(1)
assert(status(bob).reported==0)
alice.settings.dungeonPrepCollapsed=false
alice.runtime.RefreshDungeonParty()
advance(10)
assert(status(alice).reported==1)
alice.raid,bob.raid=true,true
capture(alice,'RAID_ROSTER_UPDATE');capture(bob,'RAID_ROSTER_UPDATE')
assert(status(alice).state=='raid'and status(alice).reported==0)
since=#sent+1
advance(8)
assert(#sent<since)
alice.raid,bob.raid=false,false
capture(alice,'RAID_ROSTER_UPDATE');capture(bob,'RAID_ROSTER_UPDATE')
advance(10)
assert(status(alice).reported==1)
alice.combat=true
capture(alice,'PLAYER_REGEN_DISABLED')
assert(status(alice).state=='closed'and status(alice).reported==0)
advance(1)
assert(status(bob).reported==0)
alice.combat=false
capture(alice,'PLAYER_REGEN_ENABLED')
advance(10)
assert(status(alice).reported==1)
alice.visible=false;alice.env.WorldMapFrame.scripts.OnHide()
assert(status(alice).state=='closed'and status(alice).reported==0)
alice.runtime.ApplySettings(false)
setRoster(guest)
guest.runtime.SetDungeonPartySharing(true)
advance(2)
assert(status(guest).state=='solo')
local noTransport=client('OldClient',nil,true)
noTransport.runtime.SetDungeonPartySharing(true)
assert(status(noTransport).state=='unavailable')
local badPrefix=client('InvalidPrefix',nil,false,true)
badPrefix.registrationResult=2
badPrefix.runtime.SetDungeonPartySharing(true)
assert(status(badPrefix).state=='unavailable'and badPrefix.registered=='StormUIQuest')
local legacyFailure=client('LegacyFailure')
function legacyFailure.env.RegisterAddonMessagePrefix()return 0 end
legacyFailure.runtime.SetDungeonPartySharing(true)
assert(status(legacyFailure).state=='unavailable')
local noRoster=client('BrokenRoster')
noRoster.env.GetNumRaidMembers=nil
setRoster(noRoster,guest)
noRoster.runtime.SetDungeonPartySharing(true)
advance(3)
assert(status(noRoster).state=='unavailable'and status(guest).reported==0)

local anchor,visitor=client('Anchor'),client('Visitor',nil,false,true)
setRoster(anchor,visitor)
anchor.runtime.SetDungeonPartySharing(true)
visitor.runtime.SetDungeonPartySharing(true)
advance(12)
assert(status(anchor).reported==1 and status(visitor).reported==1)
local function lastToken(client)
 return assert(packetFrom(client,'H'):match('^1|H|[^|]+|([^|]+)|'))
end
local originalToken=lastToken(anchor)
local staleHello,staleReport
for closure=1,26 do
 if closure==25 then
  staleHello,staleReport=assert(packetFrom(visitor,'H')),assert(packetFrom(visitor,'D'))
 end
 visitor.settings.dungeonPrepCollapsed=true
 visitor.runtime.RefreshDungeonParty()
 advance(1)
 assert(status(anchor).reported==0)
 if closure==25 then
  assert(lastToken(anchor)~=originalToken,'retired-token overflow must renew the local handshake')
  local before=#sent+1
  deliver(anchor,staleHello,'Visitor')
  deliver(anchor,staleReport,'Visitor')
  advance(4)
  assert(status(anchor).reported==0 and countData(before)==0,'old consent cannot authorize a new session')
 end
 visitor.settings.dungeonPrepCollapsed=false
 visitor.runtime.RefreshDungeonParty()
 advance(12)
 assert(status(anchor).reported==1 and status(visitor).reported==1,
  ('both clients must recover after closure %d'):format(closure))
end
local fresh=report(anchor,'Visitor')
deliver(anchor,staleHello,'Visitor')
deliver(anchor,staleReport,'Visitor')
assert(report(anchor,'Visitor')==fresh,'a prior hello or report cannot replace the current session')
visitor.settings.dungeonPrepCollapsed=true
visitor.runtime.RefreshDungeonParty()
local droppedRevocation
advance(1,function(packet)
 if packet.from==visitor and packet.message:find('^1|X|')then droppedRevocation=true;return true end
end)
visitor.settings.dungeonPrepCollapsed=false
visitor.runtime.RefreshDungeonParty()
advance(10)
assert(droppedRevocation and status(anchor).reported==1 and status(visitor).reported==1,
 'a fresh hello acknowledging the current token must recover from a dropped revocation')

-- A modern throttling result aborts a batch before sending later chunks.
for id=1001,1010 do visitor.log[id]={done=true}end
capture(visitor,'QUEST_LOG_UPDATE')
local failedSequence,continued
visitor.sendError=function(message)
 local sequence,part=message:match('^1|D|[^|]+|(%d+)|[^|]+|(%d)|2|')
 if sequence and not failedSequence and part=='1'then failedSequence=sequence;return 3 end
 if sequence and sequence==failedSequence then continued=true end
end
advance(12)
assert(failedSequence and not continued and report(anchor,'Visitor')[1010],
 'the modern throttle enum must abort the failed batch and allow a later retry')

local group={}
for _,name in ipairs({'Aster','Briar','Cedar','Dahlia','Elm'})do group[#group+1]=client(name)end
setRoster(unpack(group))
for _,p in ipairs(group)do p.runtime.SetDungeonPartySharing(true)end
advance(12)
for _,p in ipairs(group)do assert(status(p).reported==4,'all five consent tokens must fit in v1')end
local refreshes={}
for i,p in ipairs(group)do refreshes[i]=p.changes end
local sentBefore=countData()
advance(15)
assert(countData()>sentBefore,'heartbeats must keep sending fresh reports')
for i,p in ipairs(group)do
 assert(p.changes==refreshes[i]and status(p).reported==4,'fresh empty snapshots renew their leases without repainting')
end
group[1].log={[1001]={objectiveCount=1,lines={{current=0,count=4}}}}
capture(group[1],'QUEST_LOG_UPDATE')
advance(6)
for i=2,#group do
 local p=group[i]
 assert(p.changes==refreshes[i]+1 and report(p,'Aster')[1001].percent==0,'new progress must repaint once')
 refreshes[i]=p.changes
end
advance(15)
for i=2,#group do
 local p=group[i]
 assert(p.changes==refreshes[i]and report(p,'Aster')[1001].percent==0,'unchanged progress must remain fresh without repainting')
end
print('PASS: party opt-in, replay-safe handshake renewal, modern chat enums, unchanged report leases, strict parsing and expiry')
