-- Storm UI control effects, with native 3.3.5 aura and combat-log inputs.
do
local E=EpochModsStormscion
local A=E.Alerts
local min,max,ceil=math.min,math.max,math.ceil
local fallback=[[Interface\Icons\INV_Misc_QuestionMark]]


-- Base spell IDs recognize ranked spells through their localized spell names.
-- Treat uncertain effects as custom entries rather than guessing from an icon.
local auraFamilies={
 STUN={408,853,1833,5211,9005,20549,24394,30283,46968,47481,44572,12809,20253,20252,7922},
 SILENCE={1330,15487,18425,18498,19647,24259,25046,28730,31117,34490,47476,50613,55021,63529},
 INCAP={1776,20066,51514,19503},
 FEAR={5782,5246,5484,8122,1513,10326,33130,52435},
 HORROR={6789,64058},
 CYCLONE={33786}, BANISH={710}, POLYMORPH={118,28271,28272,61305,61721,61780}, SAP={6770},
 CHARM={605,6358}, DISORIENT={2094,31661}, FREEZE={3355,60210},
 SHACKLE={9484}, SLEEP={2637,19386}, ROOT={122,339,19185,4167,33395,64695},
 DISARM={676,51722,64044,50541,53359},
}
local priorities={}
for index,kind in ipairs(A.Kinds)do priorities[kind]=#A.Kinds-index+1 end
local auraIds=A.ControlAuraIDs or {}
for _,kind in ipairs(A.Kinds)do
 for _,id in ipairs(auraFamilies[kind]or{})do auraIds[id]=kind end
end
-- Client Spell.dbc effects MOD_SILENCE and MOD_PACIFY_SILENCE, including
-- NPC and Epoch spell IDs. Keep existing categories for combined effects.
for _,id in ipairs({
 228,851,1330,3589,3651,4243,4320,5205,6726,6942,7074,8041,8281,8359,8988,9552,10093,10576,11412,12528,
 12943,12946,15471,15487,16470,16838,17446,18278,18327,18425,18469,18498,19393,19821,22666,23010,23207,
 23417,23918,24110,24259,24619,24687,24732,24740,24753,25046,25161,25656,26053,26069,27559,27620,27814,
 28516,28618,28619,28620,28621,28730,28786,29505,29512,29904,29943,30225,30501,30504,30506,30756,
 30849,31015,31069,31117,31344,31797,32053,32690,32913,33390,33499,33686,33810,33897,33913,34087,
 34190,34490,34922,35334,35892,36022,36297,36887,36940,37031,37160,37450,37748,38146,38177,38318,
 38456,38491,38634,38850,38913,39052,39331,39810,40268,40823,41084,41168,41247,41621,42201,42205,
 42354,42398,42671,43442,43489,43523,43906,44465,44554,44565,44603,44848,44957,45602,45665,45839,
 46182,46631,47476,47585,47779,49172,49288,49439,49721,49735,49913,49914,49915,49916,50437,50613,
 51131,51316,51514,51609,51788,51897,52151,53070,53095,54022,54093,54166,55021,55314,55334,55663,
 55844,56117,56777,57490,58526,58530,58551,58891,58893,58992,59010,60778,61716,61734,61819,61834,
 62532,62826,63529,64046,64047,64048,64049,64052,64140,64189,64616,64663,64697,65542,65544,65813,
 65985,66018,66054,66490,67691,68157,68158,68159,68922,69242,71103,71441,72649,72650,73800,73801,
 73802,74347,81027,81173,81311,81344,81738,82224,82550,82563,83071,83072,83084,83634,83651,83652,
 83757,83954,84150,85598,85709,85748,86285,86471,87658,150249,150450,
})do auraIds[id]=auraIds[id]or'SILENCE'end
local lockouts={
 [1766]=5,[2139]=8,[6552]=4,[72]=6,[19647]=6,[47528]=4,[57994]=2,
 [8042]=2,[34490]=3,[15487]=5,[31935]=3,
}
-- Match status statements only. Proc chances, immunity and slows aren't control.
local statuses={petrified='STUN',sleeping='SLEEP',['unable to move']='ROOT',
 ['frozen in place']='ROOT',['cannot move']='ROOT',['fleeing in fear']='FEAR',
 ['cannot cast spells']='SILENCE',['unable to cast spells']='SILENCE',
 ['under mind control']='CHARM',['unable to act']='INCAP',['confused']='DISORIENT'}
for kind,status in pairs(A.StatusNames)do
 if kind~='SCHOOL_INTERRUPT'then statuses[status]=kind end
end
local scanner
local function scan(index)
 scanner=scanner or CreateFrame('GameTooltip','StormUIControlAuraScanner',UIParent,'GameTooltipTemplate')
 scanner:SetOwner(UIParent,'ANCHOR_NONE')
 scanner:ClearLines()
 if scanner.SetUnitDebuff then scanner:SetUnitDebuff('player',index)
 else scanner:SetUnitAura('player',index,'HARMFUL')end
 local result
 for i=2,scanner:NumLines()do
  local line=_G['StormUIControlAuraScannerTextLeft'..i]
  local text=line and line:GetText()
  if text and text~=''then
   result=false
   text=text:lower():gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
   for part in text:gmatch('[^.!;\n\r]+')do
    local status=part:match('^%s*(.-)%s*$'):gsub('^you are ',''):gsub('^you have been ','')
    status=status:gsub(' for %d+ seconds?$','')
    if statuses[status]then return statuses[status]end
   end
  end
 end
 return result
end
local function spell(id)
 local name,_,icon=GetSpellInfo(id)
 return name,icon
end

function A.CreateEngine()
 local api,entries,byId={}, {}, {}
 local names={}
 local engine={
  Data={AURA_CC=auraIds,INTERRUPT_LOCKOUT=lockouts,DisplayType={None=0,Brief=1,Full=2},PRIORITY=priorities},
  Compat={FALLBACK_ICON=fallback}, API={C_LossOfControl=api}, Modules={}, Dispatcher={},
  Log=E.Print or function()end,
 }
 for _,kind in ipairs(A.Kinds)do
  for _,id in ipairs(auraFamilies[kind]or{})do
   local name=spell(id);if name then names[name]=auraIds[id]end
  end
 end
 function engine.Compat:GetSpellInfo(id)return spell(id)end
 function engine.Compat:GetUnitDebuff(unit,index)
  if UnitDebuff then return UnitDebuff(unit,index)end
  if UnitAura then return UnitAura(unit,index,'HARMFUL')end
 end
 local function remove(index)
  byId[entries[index].spellID]=nil
  table.remove(entries,index)
 end
 function api.ClearAll()
  for i=#entries,1,-1 do remove(i)end
 end
 function api.GetActiveLossOfControlDataCount()return #entries end
 function api.HasTimedEffects()
  for _,effect in ipairs(entries)do if effect.expirationTime then return true end end
  return false
 end
 function api.GetActiveLossOfControlData(index)
  local effect=entries[index]
  if effect then
   local expires=effect.expirationTime
   effect.timeRemaining=expires and max(0,expires-GetTime())or nil
  end
  return effect
 end
 function api.RemoveExpiredEffects()
  local now,removed=GetTime(),false
  for index=#entries,1,-1 do
   local endTime=entries[index].expirationTime
   if endTime and now>=endTime then remove(index);removed=true end
  end
  return removed
 end
 function api.RemoveBySpellID(id)
  if not byId[id]then return false end
  for index,entry in ipairs(entries)do
   if entry.spellID==id then remove(index);return true end
  end
 end
 local function before(a,b)
  if a.priority~=b.priority then return a.priority>b.priority end
  if a.startTime~=b.startTime then return a.startTime>b.startTime end
  return a.spellID<b.spellID
 end
 function api.AddLossOfControlEffect(id,kind,icon,duration,expires,priority,mode,school)
  local effect=byId[id]
  local new=not effect
  if new then
   effect={spellID=id}
   byId[id]=effect
   entries[#entries+1]=effect
  end
  local now=GetTime()
  effect.locType,effect.iconTexture,effect.duration,effect.expirationTime=kind,icon,duration,expires
  effect.startTime=expires and duration>0 and expires-duration or now
  effect.priority,effect.displayType,effect.lockoutSchool=priority or priorities[kind]or 0,mode or 2,school
  effect.revision=(effect.revision or 0)+1
  table.sort(entries,before)
  return new
 end

 local listeners={}
 function engine.Dispatcher:RegisterEvent(event,owner,method)
  listeners[event]={owner,method}
 end
 function engine.Dispatcher:FireEvent(event)
  local listener=listeners[event]
  if listener then listener[1][listener[2]](listener[1],event)end
  local c=engine.Modules.LossOfControlFrameMixin
  if c.frame then c:UpdateDisplay(false)end
 end

 local tracker={activeSpells={},trackedExpires={},trackedTypes={}}
 local scanned,pass={},0
 engine.Modules.LossOfControlTracker=tracker
 function tracker:Init()
  self.frame=CreateFrame('Frame')
  self.db=engine.Settings
  self.guid=UnitGUID('player')
  self.frame:SetScript('OnEvent',function(_,event,...)
   local fn=self[event];if fn then fn(self,...)end
  end)
 end
 function tracker:PlayerAuraUpdate()
  if not self.db.enabled then return end
  for id in pairs(self.activeSpells)do self.activeSpells[id]=nil end
  local now=GetTime()
  pass=pass+1
  for index=1,40 do
   local name,_,icon,count,_,duration,expires,_,_,_,id=engine.Compat:GetUnitDebuff('player',index)
   if not name then break end
   local kind=self.db.customAuras[id]or auraIds[id]or names[name]
   if not kind and id and id>0 then
    local hit=scanned[id]
    if not hit or hit.expires~=expires or hit.count~=count or hit.name~=name then
     local ok,value=pcall(scan,index)
     if scanner and scanner.Hide then scanner:Hide()end
     if ok and value~=nil then
      hit={kind=value,expires=expires,count=count,name=name}
      scanned[id]=hit
     else hit=nil end
    end
    if hit then hit.pass=pass;kind=hit.kind end
   end
   local mode=kind and(self.db.displayTypeByKind[kind]or 2)
   if kind and id and mode~=0 and (not expires or expires<=0 or expires>now)then
    self.activeSpells[id]=true
    local endTime=expires and expires>0 and expires or nil
    if self.trackedTypes[id]~=kind or self.trackedExpires[id]~=endTime or not byId[id]then
     api.AddLossOfControlEffect(id,kind,icon or fallback,tonumber(duration)or 0,endTime,
      self.db.priorityByKind[kind],mode)
     self.trackedTypes[id],self.trackedExpires[id]=kind,endTime
    end
   end
  end
  for id,hit in pairs(scanned)do if hit.pass~=pass then scanned[id]=nil end end
  for id in pairs(self.trackedTypes)do
   if not self.activeSpells[id]then
    self.trackedTypes[id],self.trackedExpires[id]=nil,nil
    api.RemoveBySpellID(id)
   end
  end
  engine.Dispatcher:FireEvent('LOSS_OF_CONTROL_UPDATE')
 end
 function tracker:UNIT_AURA(unit)if unit=='player'then self:PlayerAuraUpdate()end end
 function tracker:PLAYER_ENTERING_WORLD()
  self.guid=UnitGUID('player')
  api.ClearAll()
  for id in pairs(self.trackedTypes)do self.trackedTypes[id],self.trackedExpires[id]=nil,nil end
  self:PlayerAuraUpdate()
 end

 local controller={}
 engine.Modules.LossOfControlFrameMixin=controller
 local function sized(widget,w,h)widget:SetWidth(w);widget:SetHeight(h)end
 local function visible(widget,show)
  if show and not widget:IsShown()then widget:Show()
  elseif not show and widget:IsShown()then widget:Hide()end
 end
 local function label(parent,size)
  local f=parent:CreateFontString(nil,'OVERLAY')
  f:SetFont(E.GetUIFontPath(),size,'OUTLINE')
  return f
 end
 local function solid(parent,layer,r,g,b,a)
  local t=parent:CreateTexture(nil,layer)
  t:SetTexture(r,g,b,a)
  return t
 end
 function controller:OnLoad()
  self.db=engine.Settings
  local f=CreateFrame('Frame',nil,UIParent)
  self.frame=f
  sized(f,268,54)
  f:SetMovable(true);f:SetClampedToScreen(true);f:RegisterForDrag('LeftButton')
  f:SetScript('OnDragStart',function()
   if self.isMoverActive and self.db.frameUnlocked and not InCombatLockdown()then f:StartMoving()end
  end)
  f:SetScript('OnDragStop',function()
   f:StopMovingOrSizing()
   if self.db.frameUnlocked then
    local p,_,relative,x,y=f:GetPoint(1)
    self.db.framePoint,self.db.frameRelative,self.db.frameX,self.db.frameY=p,relative,x,y
   end
  end)
  f.blackBg=solid(f,'BACKGROUND',0,0,0,.74);f.blackBg:SetAllPoints(f)
  f.RedLineTop=solid(f,'BORDER',.73,.13,.12,.95)
  f.RedLineBottom=solid(f,'BORDER',.73,.13,.12,.95)
  for index,line in ipairs({f.RedLineTop,f.RedLineBottom})do
   sized(line,268,1);local p=index==1 and 'TOP' or 'BOTTOM';line:SetPoint(p,f,p,0,0)
  end
  f.Icon=f:CreateTexture(nil,'ARTWORK');sized(f.Icon,42,42)
  f.Cooldown=CreateFrame('Cooldown',nil,f,'CooldownFrameTemplate')
  f.Cooldown:SetAllPoints(f.Icon);f.Cooldown:SetDrawEdge(false);f.Cooldown:EnableMouse(false)
  f.AbilityName=label(f,22)
  f.TimeLeft=CreateFrame('Frame',nil,f);sized(f.TimeLeft,45,30)
  f.TimeLeft.NumberText=label(f.TimeLeft,19)
  f.TimeLeft.SecondsText=label(f.TimeLeft,14)
  f.TimeLeft.NumberText:SetPoint('CENTER',f.TimeLeft,'CENTER',0,0)
  f.TimeLeft.SecondsText:SetPoint('LEFT',f.TimeLeft.NumberText,'RIGHT',1,0)
  f.TimeLeft.SecondsText:SetText('s')
  f:Hide()
 end
 function controller:ApplyVisualOptions()
  visible(self.frame.blackBg,self.db.showBackground);visible(self.frame.RedLineTop,self.db.showRedLines)
  visible(self.frame.RedLineBottom,self.db.showRedLines)
 end
 function controller:ApplyPosition()
  local f,db=self.frame,self.db
  f:ClearAllPoints();f:SetPoint(db.framePoint or 'CENTER',UIParent,db.frameRelative or 'CENTER',db.frameX or 0,db.frameY or 0)
  f:SetScale(db.frameScale or 1)
  f:EnableMouse(self.isMoverActive and db.frameUnlocked or false)
 end
 function controller:SetTimeLeft(remaining)
  local display=self.frame.TimeLeft
  visible(display,remaining and remaining>0)
  if remaining and remaining>0 then
   local text=self.db.timerDecimal and ('%.1f'):format(remaining) or tostring(ceil(remaining))
   if text~=self.lastText then display.NumberText:SetText(text);self.lastText=text end
  end
 end
 function controller:SetUpDisplay(effect)
  local f=self.frame
  f.Icon:SetTexture(effect.iconTexture or fallback)
  f.Icon:ClearAllPoints();f.Icon:SetPoint('LEFT',f,'LEFT',6,0)
  local name=effect.label or E.Alerts.KindLabels and E.Alerts.KindLabels[effect.locType]or effect.locType
  if effect.locType=='SCHOOL_INTERRUPT'and effect.lockoutSchool and CombatLog_String_SchoolString then
   name=name..' ('..CombatLog_String_SchoolString(effect.lockoutSchool)..')'
  end
  f.AbilityName:SetText(name or '')
  f.AbilityName:ClearAllPoints();f.AbilityName:SetPoint('LEFT',f.Icon,'RIGHT',7,0)
  f.TimeLeft:ClearAllPoints()
  if self.db.dynamicTextOn then f.TimeLeft:SetPoint('LEFT',f.AbilityName,'RIGHT',9,0)
  else f.TimeLeft:SetPoint('RIGHT',f,'RIGHT',-8,0)end
  local timed=effect.duration>0 and effect.expirationTime and effect.displayType==2
  visible(f.Cooldown,timed)
  if timed then f.Cooldown:SetCooldown(effect.startTime,effect.duration)end
  self:ApplyVisualOptions()
 end
 function controller:EnableUpdate()
  if self.frame.isUpdating then return end
  self.frame.isUpdating=true
  self.frame:SetScript('OnUpdate',function(_,dt)self:OnUpdate(dt)end)
 end
 function controller:DisableUpdate()
  self.frame.isUpdating=false;self.frame:SetScript('OnUpdate',nil);self.frame:Hide()
  self.lastEffect,self.lastStartTime,self.lastMode=nil,nil,nil
 end
 local preview={locType='STUN',spellID=853,duration=6,displayType=2}
 function controller:UpdateDisplay()
  local now,chosen=GetTime()
  if self.isMoverActive then
   if not self.previewStart or now-self.previewStart>=6 then self.previewStart=now end
   preview.iconTexture=select(2,spell(853))or fallback
   preview.startTime,preview.expirationTime=self.previewStart,self.previewStart+6
   chosen=preview
  else
   for _,effect in ipairs(entries)do
    local displayEnd=effect.displayType==1 and effect.startTime+1.3 or effect.expirationTime
    if (not displayEnd or displayEnd>now)and(not chosen or effect.priority>chosen.priority
     or effect.priority==chosen.priority and effect.startTime>=chosen.startTime)then chosen=effect end
   end
   if not chosen and A.OutgoingIndicator then chosen=A.OutgoingIndicator(now)end
  end
  if not chosen then
   self:DisableUpdate()
   -- A brief display can hide while the logical effect is still tracked.
   if api.HasTimedEffects()then A.Wake()end
   return
  end
  local f=self.frame
  local changed=self.lastEffect~=chosen or self.lastStartTime~=chosen.startTime or self.lastRevision~=chosen.revision
  if changed or self.lastMode~=chosen.displayType
   or self.lastTextMode~=self.db.showStatusText or self.lastPlacement~=self.db.dynamicTextOn then
   self:SetUpDisplay(chosen)
   self.lastEffect,self.lastStartTime,self.lastMode=chosen,chosen.startTime,chosen.displayType
   self.lastTextMode,self.lastPlacement,self.lastRevision=self.db.showStatusText,self.db.dynamicTextOn,chosen.revision
   if changed then
    self.animationsAt=self.db.enableAnimations and now or nil
    if self.db.soundEnabled and not self.isMoverActive and PlaySound then PlaySound('igQuestLogOpen')end
   end
  end
  local remaining=chosen.duration>0 and chosen.expirationTime and chosen.displayType==2 and chosen.expirationTime-now or nil
  self:SetTimeLeft(remaining)
  local reduced=E.ReducedMotion and E.ReducedMotion()
  local pulse=not reduced and self.db.enablePulse and #entries>1
  if reduced then self.animationsAt=nil end
  if self.animationsAt then
   local speed=min(1,(now-self.animationsAt)/.18)
   f:SetAlpha(.55+.45*speed)
   if speed>=1 then self.animationsAt=nil end
  elseif pulse then f:SetAlpha(.8+.2*math.cos(now*10))
  else f:SetAlpha(1)end
  visible(f,true)
  if chosen.expirationTime or chosen.displayType==1 or self.animationsAt or pulse then
   self:EnableUpdate()
  else
   f.isUpdating=false;f:SetScript('OnUpdate',nil)
  end
  return true
 end
 function controller:OnUpdate(elapsed)
  self.elapsed=(self.elapsed or 0)+elapsed
  if self.elapsed<.05 then return end
  self.elapsed=0
  api.RemoveExpiredEffects()
  self:UpdateDisplay(false)
 end
 function controller:SetMoverEnabled(enabled)
  self.isMoverActive=enabled;self.previewStart=nil
  self:ApplyPosition()
  self:UpdateDisplay(false)
 end
 return engine
end
end
