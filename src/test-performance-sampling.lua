local now,combat,raid,loaded,cpu=0,false,0,3,100
function GetTime()return now end
function UnitAffectingCombat()return combat end
function GetNumRaidMembers()return raid end
function GetFramerate()return 75 end
function CreateFrame()return {SetScript=function(self,k,v)self[k]=v end}end
function GetNumAddOns()return 4 end
function GetAddOnInfo(i)return ({'EpochModsStormscion','Other','StormUIQuesting','StormUIGroupFrames'})[i]end
function IsAddOnLoaded(i)return i<=loaded end
function GetAddOnMemoryUsage(name)assert(name~='Other');return 1024 end
function GetAddOnCPUUsage()return cpu end
function UpdateAddOnCPUUsage()end
function GetCVar()return '1'end
EpochModsStormscion={}
dofile('epoch-mods-diagnostics.lua')
local D=EpochModsStormscion.Diagnostics
assert(not D.driver and not D.Sample())
D.StartSampling();assert(D.samples[1].memoryKB==2048)
EpochModsStormscion.CountSample('barDraw')
EpochModsStormscion.CountSample('barRead')
EpochModsStormscion.CountSample('barRead')
EpochModsStormscion.CountSample('other')
for i=1,13 do EpochModsStormscion.SampleDungeonCast(i);EpochModsStormscion.SampleDungeonCast(i)end
local function advance()
 now=now+5;cpu=cpu+10;D.driver:OnUpdate(5)
 return D.samples[#D.samples]
end
raid,combat=40,true
assert(advance().rate==4)
assert(D.Report():find('Raid 40 combat  75 FPS  2.0 MiB  CPU 4.0 ms/s',1,true))
loaded=4
function GetFramerate()return 51 end
assert(not advance().rate and D.samples[3].loaded==3)
cpu=0;assert(not advance().rate)
for i=1,33 do advance()end
assert(D.Report():find('Lowest sampled FPS 51 at 10s (Raid 40 combat)',1,true))
assert(D.Report():find('Peak interval CPU 6.0 ms/s',1,true))
assert(not D.sampling and not D.driver.OnUpdate and #D.samples==37)
assert(not EpochModsStormscion.CountSample and not D.counts.other)
assert(not EpochModsStormscion.SampleDungeonCast and #D.casts==12 and D.casts[12]==12)
assert(D.Report():find('1 draws  ·  2 reads',1,true) and D.Report():find('Median sampled FPS 51.0',1,true))
assert(D.Report():find('Memory change +1.00 MiB',1,true))
D.ClearReport();GetAddOnMemoryUsage=nil;GetCVar=nil
assert(not D.counts)
D.StartSampling();assert(not advance().rate and not D.Report():find('MiB'))
for i=1,100 do D.Sample()end
assert(#D.samples==D.maxSamples)
D.StopAll();assert(not D.driver.OnUpdate)
print('PASS: bounded diagnostics, loaded packs, rate resets, raid context and optional APIs')
