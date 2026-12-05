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
