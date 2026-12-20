-- Explicit, bounded runtime tools. Offline regression suites stay outside WoW.
do
local E=EpochModsStormscion
local D={previews={},samples={},maxSamples=36};E.Diagnostics=D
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
function D.Sample(label)
 if not D.sampling then return false,'Start sampling first.'end
 if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage()end
 local row={time=clock()-D.started,label=label or'mark',memoryKB=GetAddOnMemoryUsage and GetAddOnMemoryUsage('EpochModsStormscion')or 0}
 if GetAddOnMemoryUsage and E.CombatText then row.memoryKB=row.memoryKB+GetAddOnMemoryUsage('StormUICombatText')end
 if GetAddOnMemoryUsage and E.CombatMeter then row.memoryKB=row.memoryKB+GetAddOnMemoryUsage('StormUICombatMeter')end
 if GetCVar and GetCVar('scriptProfile')=='1'and GetAddOnCPUUsage then
  if UpdateAddOnCPUUsage then UpdateAddOnCPUUsage()end
  row.cpuMS=GetAddOnCPUUsage('EpochModsStormscion')
  if E.CombatText then row.cpuMS=row.cpuMS+GetAddOnCPUUsage('StormUICombatText')end
  if E.CombatMeter then row.cpuMS=row.cpuMS+GetAddOnCPUUsage('StormUICombatMeter')end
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
 for _,row in ipairs(D.samples)do lines[#lines+1]=string.format('%.0fs  %s  %.1f MiB%s',row.time,row.label,row.memoryKB/1024,row.cpuMS and string.format('  CPU %.1f ms',row.cpuMS)or'')end
 return table.concat(lines,'\n')
end
end
