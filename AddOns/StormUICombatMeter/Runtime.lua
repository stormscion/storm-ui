local E=EpochModsStormscion
local M,L=E.CombatMeter,E.CombatMeterLoader
local driver=CreateFrame('Frame')
local nextCheck,nextPaint,nextTools=0,0,0
local active,ticking,editing
local rosterRevision=0
local events={'COMBAT_LOG_EVENT_UNFILTERED','UNIT_PET','PLAYER_ROLES_ASSIGNED','ROLE_CHANGED_INFORM',
 'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_DEAD','PLAYER_ALIVE',
 'READY_CHECK','READY_CHECK_CONFIRM','READY_CHECK_FINISHED','PLAYER_TARGET_CHANGED','RAID_TARGET_UPDATE','PARTY_LEADER_CHANGED'}
local roles={TANK='TANK',HEALER='HEALER',DAMAGER='DAMAGER'}
local function yes(value)return value==true or value==1 end
local function raidOfficer()
 return IsRaidLeader and yes(IsRaidLeader())or IsRaidOfficer and yes(IsRaidOfficer())
end

local function raidChanged()
 M.raidRevision=M.raidRevision+1
 M.Wake()
end

function M.CanReadyCheck()
 if not active or not DoReadyCheck or M.readyRequestedUntil or M.readyCheck and not M.readyCheck.finished then return false end
 if GetReadyCheckTimeLeft and (GetReadyCheckTimeLeft()or 0)>0 then return false end
 local raid,party=L.GroupSize()
 if raid>0 then return raidOfficer()end
 return party>0 and IsPartyLeader and yes(IsPartyLeader())
end

function M.BeginReadyCheck()
 if not M.CanReadyCheck()then return end
 M.readyRequestedUntil=GetTime()+2
 DoReadyCheck()
 raidChanged()
end

function M.CanMarkTarget()
 if not active or not SetRaidTarget or not UnitGUID('target')then return false end
 local raid,party=L.GroupSize()
 if raid>0 then return raidOfficer()end
 return party>0
end

function M.MarkTarget(guid,index)
 if not M.CanMarkTarget()or guid~=UnitGUID('target')or type(index)~='number'or index%1~=0 or index<0 or index>8 then return end
 if index>0 and GetRaidTargetIndex and GetRaidTargetIndex('target')==index then return end
 SetRaidTarget('target',index)
 raidChanged()
end

local function sampleReady(check)
 if not GetReadyCheckStatus then return end
 for guid,member in pairs(check.members)do
  local owner=M.roster[guid]
  if member.status=='waiting'and owner and UnitGUID(owner.unit)==guid then
   local status=GetReadyCheckStatus(owner.unit)
   if status=='ready'or status=='notready'then member.status=status end
  end
 end
end

local function readyEvent(event,unit,answer)
 local check=M.readyCheck
 if event=='READY_CHECK'then
  local raid,party=L.GroupSize()
  if raid==0 and party==0 then return end
  M.readyRequestedUntil=nil
  local duration=type(answer)=='number'and answer>0 and math.min(answer,120)or 30
  check={initiator=type(unit)=='string'and unit or nil,deadline=GetTime()+duration,members={}}
  for guid,owner in pairs(M.roster)do check.members[guid]={name=owner.name,status='waiting'}end
  M.readyCheck=check
  sampleReady(check)
 elseif not check or check.finished then return
 elseif event=='READY_CHECK_CONFIRM'then
  local guid=type(unit)=='string'and UnitGUID(unit)
  local member=guid and check.members[guid]
  if member and M.roster[guid]and (answer==1 or answer==0 or type(answer)=='boolean')then
   member.status=yes(answer)and 'ready'or 'notready'
  else sampleReady(check)end
 else
  sampleReady(check)
  check.finished=true
 end
 raidChanged()
end

local function roleOf(unit)
 if not UnitGroupRolesAssigned then return end
 local tank,healer,damage,role=UnitGroupRolesAssigned(unit)
 if tank==true or tank==1 then return 'TANK' end
 if healer==true or healer==1 then return 'HEALER' end
 if damage==true or damage==1 then return 'DAMAGER' end
 return roles[role]or roles[tank]
end

local function bindPet(owner,unit)
 local previous=owner.petGUID
 local guid=UnitGUID(unit)
 if guid==owner.guid then guid=nil end
 if previous and previous~=guid then
  if M.pets[previous]==owner.guid then M.pets[previous]=nil end
  M.ForgetInterruptCaster(owner,previous)
 end
 if guid then M.pets[guid]=owner.guid end
 owner.petGUID=guid
end

local function addUnit(unit,pet)
 local guid=UnitGUID(unit)
 if not guid then return end
 local className,class=UnitClass(unit)
 local owner=M.roster[guid]or {guid=guid}
 owner.unit,owner.name,owner.class,owner.className,owner.role,owner.rosterRevision=unit,UnitName(unit)or UNKNOWN or 'Unknown',
  class,className,roleOf(unit),rosterRevision
 owner.petUnit=pet
 M.roster[guid]=owner
 M.units[#M.units+1]=unit
 bindPet(owner,pet)
end

function M.Specialization(actor,now)
 local owner=M.roster[actor.guid]
 if not owner then return actor.specName,actor.specIcon end
 if not owner.specNext or now>=owner.specNext then
  owner.specNext=now+3
  if owner.guid==M.playerGUID then
   local tab=E.SpellRules and E.SpellRules.Specialization(owner.class)
   if tab and GetTalentTabInfo then owner.specName,owner.specIcon=GetTalentTabInfo(tab,nil,nil,GetActiveTalentGroup and GetActiveTalentGroup())
   else owner.specName,owner.specIcon=nil,nil end
  elseif not owner.specUntil or now>=owner.specUntil then
   owner.specName,owner.specIcon=nil,nil
   local library=LibStub and LibStub('LibGroupTalents-1.0',true)
   if library and library.GetGUIDTalentSpec and library.GetTalentTabInfo and UnitGUID(owner.unit)==owner.guid then
    local tab=library:GetGUIDTalentSpec(owner.guid)
    if type(tab)=='number'and tab>0 then
     owner.specName,owner.specIcon=library:GetTalentTabInfo(owner.unit,tab)
     if owner.specName then owner.specUntil=now+30 end
    end
   end
  end
 end
 if not owner.specName and owner.guid~=M.playerGUID then M.RequestInspection(owner,now)end
 actor.specName,actor.specIcon=owner.specName,owner.specIcon
 return owner.specName,owner.specIcon
end

local function rebuildRoster()
 local raid,party=L.GroupSize()
 rosterRevision=rosterRevision+1
 wipe(M.pets);wipe(M.units)
 M.playerGUID=UnitGUID('player')
 if raid>0 then
  for i=1,raid do addUnit('raid'..i,'raidpet'..i)end
 end
 local player=M.roster[M.playerGUID]
 if not player or player.rosterRevision~=rosterRevision then addUnit('player','pet')end
 if raid==0 then
  for i=1,party do addUnit('party'..i,'partypet'..i)end
 end
 for guid,owner in pairs(M.roster)do
  if owner.rosterRevision~=rosterRevision then
   M.roster[guid]=nil
   if M.recent then M.recent[guid]=nil end
   if M.readyCheck then M.readyCheck.members[guid]=nil end
  end
 end
 if raid==0 and party==0 then M.readyCheck,M.readyRequestedUntil=nil,nil end
 M.SetInterruptTracking(M.cfg.trackInterruptUses==true and raid==0 and party>0)
 M.DefensivesChanged()
 raidChanged()
 M.Changed()
end

local function selectSession()
 local name,kind,difficulty=GetInstanceInfo()
 if kind=='party'or kind=='raid'then
  name=name or 'Instance'
  M.SelectSession(kind..':'..name..':'..tostring(difficulty or 0),name,M.cfg.autoSession,GetTime())
 else
  M.SelectSession(nil,nil,M.cfg.autoSession,GetTime())
 end
end

local function groupFighting()
 for _,unit in ipairs(M.units)do
  if UnitAffectingCombat(unit)then return true end
 end
end

local function canShow()
 return active and not editing and not M.cfg.hidden
end

local function stop()
 ticking=nil
 driver:SetScript('OnUpdate',nil)
end
local function tick(_,elapsed)
 local now=GetTime()
 if M.readyRequestedUntil and now>=M.readyRequestedUntil then
  M.readyRequestedUntil=nil
  raidChanged()
 end
 local check=M.readyCheck
 if check and not check.finished and now>=check.deadline then readyEvent('READY_CHECK_FINISHED')end
 if M.fighting and now>=nextCheck then
  nextCheck=now+.5
  if groupFighting()then M.combatSeen=now
  elseif M.pull.encounterID then
   -- A client or server may omit ENCOUNTER_END on a wipe or disconnect.
   if now-math.max(M.lastHostile,M.lastAction,M.combatSeen or 0)>=30 then M.EndPull(now)end
  elseif now-M.lastHostile>=2.5 then M.EndPull(now)end
 end
 if canShow()and M.view then
  local tools=M.tools and M.tools:IsShown()and M.tools
  if tools and now>=nextTools and (M.ToolsDirty(tools)or tools.timed and tools.second~=math.floor(now))then
   nextTools=now+.25
   M.PaintTools(now)
  end
  local fading=M.Fade(elapsed)
  L.TickBars(M.view,elapsed)
  local second=M.fighting and math.floor(M.FightTime(now))or -1
  if now>=nextPaint and (M.view.revision~=M.revision or M.view.second~=second)then
   nextPaint=now+.25
   M.Paint(now,second)
  end
  if tools and (tools.timed or M.ToolsDirty(tools))then return end
  if fading or M.view.hasAnimation or M.view.revision~=M.revision or M.view.second~=second then return end
 end
 if not M.fighting and not M.readyRequestedUntil and not (check and not check.finished)then stop()end
end

function M.Wake()
 if not active or ticking or not (M.fighting or canShow()or M.readyRequestedUntil or M.readyCheck and not M.readyCheck.finished)then return end
 ticking=true
 driver:SetScript('OnUpdate',tick)
end

local function updateWindow()
 if canShow()then
  M.ShowView()
  M.Changed()
 elseif M.view then
  M.HideView()
 end
end

function M.SetEditing(value)
 editing=value and true or nil
 updateWindow()
end

function M.SaveHistory()
 if not M.history or not M.session then return end
 M.EndPull(GetTime())
 M.Archive(M.session==M.outdoor and M.instance or M.outdoor)
 M.Archive(M.session)
 M.session,M.pull,M.instance,M.outdoor,M.instanceKey=nil,nil,nil,nil,nil
 M.instanceName=nil
 M.aggregate=nil
 M.SetInterruptTracking(false)
 M.readyCheck,M.readyRequestedUntil=nil,nil
end

function M.ApplySettings(eligible,cfg,event)
 M.cfg=cfg
 if eligible then
  local starting=not active
  if starting then
   active=true
   StormUICombatMeterHistory=M.LoadHistory(StormUICombatMeterHistory)
   for _,name in ipairs(events)do driver:RegisterEvent(name)end
   local startOK,result=pcall(driver.RegisterEvent,driver,'ENCOUNTER_START')
   if startOK and result~=false then
    local endOK,registered=pcall(driver.RegisterEvent,driver,'ENCOUNTER_END')
    if not endOK or registered==false then driver:UnregisterEvent('ENCOUNTER_START')end
   end
  end
  if starting or not event or event=='PLAYER_ENTERING_WORLD'then M.playerCombat=UnitAffectingCombat('player')end
  if starting or not event or event=='RAID_ROSTER_UPDATE'or event=='PARTY_MEMBERS_CHANGED'or event=='PLAYER_ENTERING_WORLD'then
   if event=='PLAYER_ENTERING_WORLD'then
    M.readyCheck,M.readyRequestedUntil=nil,nil
    M.SetInterruptTracking(false)
    for _,owner in pairs(M.roster)do owner.defensives=nil end
   end
   rebuildRoster()
  end
  if starting or not event or event=='PLAYER_ENTERING_WORLD'or event=='ZONE_CHANGED_NEW_AREA'
   or event=='RAID_ROSTER_UPDATE'or event=='PARTY_MEMBERS_CHANGED'then selectSession()end
  if starting or not event then updateWindow()else M.Wake()end
 else
  if active then
   active=false
   M.EndPull(GetTime())
   M.readyCheck,M.readyRequestedUntil=nil,nil
   M.SetInterruptTracking(false)
   wipe(M.roster);wipe(M.pets);wipe(M.guardians);wipe(M.units)
   driver:UnregisterAllEvents()
   stop()
   updateWindow()
  end
  if cfg.enabled~=true and M.session then
   M.SaveHistory()
   M.ClearView()
  end
 end
end

driver:SetScript('OnEvent',function(_,event,...)
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then M.CombatLog(...)
 elseif event=='ENCOUNTER_START'then M.StartEncounter(GetTime(),...)
 elseif event=='ENCOUNTER_END'then
  local id,_,_,_,success=...
  M.FinishEncounter(GetTime(),id,success)
 elseif event=='UNIT_PET'then
  local unit=...
  local owner=unit and M.roster[UnitGUID(unit)]
  if owner and (owner.unit==unit or unit=='player')then
   bindPet(owner,unit=='player'and 'pet'or owner.petUnit)
   if M.interruptTracking then M.InterruptsChanged()end
  end
 elseif event=='PLAYER_ROLES_ASSIGNED'or event=='ROLE_CHANGED_INFORM'then rebuildRoster()
 elseif event=='READY_CHECK'or event=='READY_CHECK_CONFIRM'or event=='READY_CHECK_FINISHED'then readyEvent(event,...)
 elseif event=='PLAYER_TARGET_CHANGED'or event=='RAID_TARGET_UPDATE'or event=='PARTY_LEADER_CHANGED'then raidChanged()
 else
  M.playerCombat=event=='PLAYER_REGEN_DISABLED'or event~='PLAYER_REGEN_ENABLED'and UnitAffectingCombat('player')
  if M.fighting then nextCheck=0 end
  M.Changed()
 end
end)

-- Wrath's talent-ready event can arrive without a GUID. Use one inspect at a
-- time and discard replies when another caller took over the inspect target.
do
local M=EpochModsStormscion.CombatMeter
local queued={}
local frame,pending,issuing
local nextRequest=0

local function canInspect()
 return not (InCombatLockdown() or M.playerCombat or M.fighting or InspectFrame and InspectFrame:IsShown())
end

local function finish(clearTarget)
 pending=nil
 frame:UnregisterEvent('INSPECT_TALENT_READY')
 if clearTarget and ClearInspectPlayer and canInspect()then ClearInspectPlayer()end
 if not next(queued)then frame:SetScript('OnUpdate',nil)end
end

function M.CancelInspections()
 wipe(queued)
 if not frame then return end
 if pending then
  nextRequest=math.max(nextRequest,GetTime()+1.5)
  finish(true)
 end
 frame:SetScript('OnUpdate',nil)
end

local function inspectUnit(owner)
 return owner and UnitGUID(owner.unit)==owner.guid and CanInspect(owner.unit)
  and (not CheckInteractDistance or CheckInteractDistance(owner.unit,1))
end

local function readTalents(_,_,guid)
 local request=pending
 if not request or type(guid)=='string'and guid~=request.guid then return end
 local owner=M.roster[request.guid]
 local now=GetTime()
 if canInspect()and inspectUnit(owner)and owner.unit==request.unit then
  local group=GetActiveTalentGroup and GetActiveTalentGroup(true)
  local first=GetTalentTabInfo(1,true,nil,group)
  if first and first==request.firstTree then
   local best,icon,highest=nil,nil,0
   for tab=1,3 do
    local name,texture,spent=GetTalentTabInfo(tab,true,nil,group)
    spent=tonumber(spent)or 0
    if spent>highest then best,icon,highest=name,texture,spent
    elseif spent==highest then best,icon=nil,nil end
   end
   if best then
    owner.specName,owner.specIcon,owner.specUntil=best,icon,now+300
    M.Changed()
   end
  end
 end
 finish(true)
end

local function inspectTick()
 local now=GetTime()
 if not canInspect()then M.CancelInspections();return end
 if pending then
  if now>=pending.expires then nextRequest=now+1.5;finish(true)end
  return
 end
 if now<nextRequest then return end
 for guid in pairs(queued)do
  queued[guid]=nil
  local owner=M.roster[guid]
  if inspectUnit(owner)and not owner.specName then
   local unit=owner.unit
   pending={guid=guid,unit=unit,expires=now+4}
   nextRequest=now+1.5
   owner.inspectRetry=now+20
   frame:RegisterEvent('INSPECT_TALENT_READY')
   issuing=true
   NotifyInspect(unit)
   issuing=nil
   if pending then pending.firstTree=GetTalentTabInfo(1,true)end
   return
  end
 end
 frame:SetScript('OnUpdate',nil)
end

function M.RequestInspection(owner,now)
 if not(NotifyInspect and CanInspect and GetTalentTabInfo and hooksecurefunc)or not canInspect()
  or owner.inspectRetry and now<owner.inspectRetry or queued[owner.guid]or not inspectUnit(owner)then return end
 if not frame then
  frame=CreateFrame('Frame')
  frame:SetScript('OnEvent',readTalents)
  nextRequest=math.max(nextRequest,now+1)
  hooksecurefunc('NotifyInspect',function()
   if issuing then return end
   nextRequest=math.max(nextRequest,GetTime()+4)
   if pending then finish(false)end
  end)
 end
 queued[owner.guid]=true
 frame:SetScript('OnUpdate',inspectTick)
end
end
