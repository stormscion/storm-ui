-- Explicit, bounded runtime tools. Offline regression suites stay outside WoW.
do
local E=EpochModsStormscion
local D={previews={},samples={},maxSamples=40};E.Diagnostics=D
local nextExpiry,tick,updating
local function clock()return GetTime()end
local function notify()
 if D.stopping then return end
 if D.Refresh then D.Refresh()end
 if E.RefreshModulePreviewControls then E.RefreshModulePreviewControls()end
end
local function syncClock()
 local wanted=not not(D.sampling or D.simulating or nextExpiry)
 if wanted==not not updating then return end
 updating=wanted
 if not D.driver then D.driver=CreateFrame('Frame')end
 D.driver:SetScript('OnUpdate',wanted and tick or nil)
end
local function syncPreviews()
 nextExpiry=nil
 for _,deadline in pairs(D.previews)do
  if type(deadline)=='number'and(not nextExpiry or deadline<nextExpiry)then nextExpiry=deadline end
 end
 syncClock()
end
tick=function(_,dt)
 local now=clock()
 if nextExpiry and now>=nextExpiry then
  for kind,deadline in pairs(D.previews)do if type(deadline)=='number'and now>=deadline then D.Preview(kind,false)end end
 end
 if D.sampling and now>=D.sampleEnd then D.StopSampling()
 elseif D.sampling and now>=D.nextSample then D.Sample('sample');D.nextSample=now+5 end
 if D.simulating and D.DrawSimulation then D.simElapsed=(D.simElapsed or 0)+dt;if D.simElapsed>=.03 then D.simElapsed=0;D.DrawSimulation(now)end end
end
function D.Preview(kind,value)
 if value and InCombatLockdown and InCombatLockdown()then return false,'Start previews outside combat.'end
 local object=kind=='resources'and E.Resources or kind=='nameplates'and E.Nameplates or kind=='playerframe'and E.PlayerFrame or kind=='auras'and E.PlayerAuras or kind=='healing'and E.NativeHealPrediction or kind=='alerts'and E.Alerts or kind=='cooldowns'and E.Cooldowns or kind=='combatText'and E.CombatTextLoader or kind=='displays'and E.TextDisplays or kind=='itemrack'and E.ItemRackIntegration
 if value then
  if not object or not object.Preview then return false,'Module unavailable.'end
  local ok,result,message=pcall(object.Preview,true)
  if not ok then return false,tostring(result)end
  if result==false then return false,message or'Enable the module to preview it.'end
  D.previews[kind]=(kind=='resources'or kind=='playerframe'or E.Setup and E.Setup.holdPreview)and true or clock()+(kind=='auras'and 5 or kind=='displays'and 7 or 10)
 else
  D.previews[kind]=nil
  if object then
   if kind=='auras'and object.StopPreview then object.StopPreview()
   elseif object.Preview then object.Preview(false)end
  end
 end
 syncPreviews()
 notify();return true
end
-- Discover load-on-demand packs only at sample time. Never enable profiling
-- or force a database to load just to measure it.
local function counters()
 local memory,cpu,count,largest,peak=0,0,0,nil,0
 local profiling=GetCVar and GetCVar('scriptProfile')=='1' and GetAddOnCPUUsage and UpdateAddOnCPUUsage
 if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage()end
 if profiling then UpdateAddOnCPUUsage()end
 local function read(name)
  local used=GetAddOnMemoryUsage and GetAddOnMemoryUsage(name)
  if used and used>peak then largest,peak=name,used end
  memory=memory+(used or 0);count=count+1
  if profiling then cpu=cpu+(GetAddOnCPUUsage(name)or 0)end
 end
 if GetNumAddOns and GetAddOnInfo and IsAddOnLoaded then
  for i=1,GetNumAddOns()do
   local name=GetAddOnInfo(i)
   if name and (name=='EpochModsStormscion'or name:match('^StormUI'))and IsAddOnLoaded(i)then read(name)end
  end
 else
  read('EpochModsStormscion')
  if E.CombatText then read('StormUICombatText')end
  if E.CombatMeter then read('StormUICombatMeter')end
 end
 return GetAddOnMemoryUsage and memory or nil,profiling and cpu or nil,count,largest,peak
end
local function context()
 local raid=GetNumRaidMembers and GetNumRaidMembers()or 0
 local party=GetNumPartyMembers and GetNumPartyMembers()or 0
 local group=raid>0 and 'Raid '..raid or party>0 and 'Party '..(party+1)or 'Solo'
 if UnitAffectingCombat and UnitAffectingCombat('player')then return group..' combat'end
 if IsResting and IsResting()then return group..' resting'end
 return group
end
function D.Sample(label)
 if not D.sampling then return false,'Start sampling first.'end
 local row={time=clock()-D.started,label=label or'mark',context=context(),fps=GetFramerate and GetFramerate()}
 row.memoryKB,row.cpuMS,row.loaded,row.largest,row.peakKB=counters()
 local prev=D.samples[#D.samples]
 if prev and row.cpuMS and prev.cpuMS and row.cpuMS>=prev.cpuMS and row.time>prev.time and row.loaded==prev.loaded then
  row.rate=(row.cpuMS-prev.cpuMS)/(row.time-prev.time)
 end
 if #D.samples>=D.maxSamples then table.remove(D.samples,1)end
 D.samples[#D.samples+1]=row;notify();return row
end
function D.StartSampling()
 if D.sampling then return true end
 D.samples={};D.started=clock();D.sampling=true;D.sampleEnd=D.started+180;D.nextSample=D.started+5
 D.Sample('start');syncClock();notify();return true
end
function D.StopSampling()
 if D.sampling then D.Sample('stop');D.sampling=false end
 syncClock()
 notify()
end
function D.ClearReport()D.samples={};notify()end
function D.SetSimulation(value)
 D.simulating=not not value
 if D.simulating then D.simStarted=clock()elseif D.DrawSimulation then D.DrawSimulation()end
 syncClock()
 notify()
end
function D.StopAll()
 if D.stopping then return end
 D.stopping=true
 D.StopSampling();D.simulating=false
 local trackedPlayer,trackedAuras,trackedHealing,trackedAlerts,trackedCooldowns=
  D.previews.playerframe,D.previews.auras,D.previews.healing,D.previews.alerts,D.previews.cooldowns
 for kind in pairs(D.previews)do D.Preview(kind,false)end
 -- Also stop runtime previews started from a module's own preview shortcut.
 if E.Resources then
  local R=E.Resources
  if R.LaneAPI and R.LaneAPI.Preview and R.LaneAPI.Preview()then R.Preview(false);R.SetUnlocked(false)end
 end
 if E.Nameplates and E.Nameplates.preview then E.Nameplates.Preview(false)end
 if not trackedAuras and E.PlayerAuras and E.PlayerAuras.StopPreview then E.PlayerAuras.StopPreview()end
 if not trackedHealing and E.NativeHealPrediction then E.NativeHealPrediction.Preview(false)end
 if not trackedPlayer and E.PlayerFrame and E.PlayerFrame.StopPreview then E.PlayerFrame.StopPreview()end
 if not trackedAlerts and E.Alerts then E.Alerts.Preview(false)end
 if not trackedCooldowns and E.Cooldowns then E.Cooldowns.Preview(false)end
 if E.TextDisplays then E.TextDisplays.StopPreview()end
 if E.CombatText then
  if E.CombatText.unlocked then E.CombatText.SetUnlocked(false)
  elseif E.CombatText.preview then E.CombatText.Preview(false)end
 end
 syncClock()
 if D.DrawSimulation then D.DrawSimulation()end
 D.stopping=nil
 notify()
end
function D.Report()
 local lines={'Storm UI '..tostring(E.version),'Samples: '..#D.samples..(D.sampling and' (collecting)'or' (stopped)')}
 local client=E.Client
 if client and client.capabilities then
  local caps=client.capabilities
  lines[#lines+1]=string.format('Client %s (%s)   ·   Spell lookup %s   ·   Addon metadata %s',
   client.kind or 'unknown',client.interface or '?',caps.GetSpellInfo or 'unavailable',caps.GetAddOnMetadata or 'unavailable')
  lines[#lines+1]=string.format('Bag slots %s   ·   Bag items %s   ·   Item info %s',
   caps.GetContainerNumSlots or 'unavailable',caps.GetContainerItem or 'unavailable',caps.GetItemInfo or 'unavailable')
 end
 local last=D.samples[#D.samples]
 local lowest,peak
 for _,row in ipairs(D.samples)do
  if row.fps and (not lowest or row.fps<lowest.fps)then lowest=row end
  if row.rate and (not peak or row.rate>peak.rate)then peak=row end
 end
 if lowest then
  lines[#lines+1]=string.format('Lowest sampled FPS %.0f at %.0fs (%s)',lowest.fps,lowest.time,lowest.context)
 end
 if peak then
  lines[#lines+1]=string.format('Peak interval CPU %.1f ms/s at %.0fs (%s)',peak.rate,peak.time,peak.context)
 end
 if last and last.largest then
  lines[#lines+1]=string.format('%d loaded  ·  Largest %s (%.1f MiB)',last.loaded,last.largest,last.peakKB/1024)
 end
 for i=#D.samples,1,-1 do
  local row=D.samples[i]
  lines[#lines+1]=string.format('%.0fs  %s  %s%s%s%s',row.time,row.label,row.context,
   row.fps and string.format('  %.0f FPS',row.fps)or'',
   row.memoryKB and string.format('  %.1f MiB',row.memoryKB/1024)or'',
   row.rate and string.format('  CPU %.1f ms/s',row.rate)or'')
 end
 return table.concat(lines,'\n')
end
end
