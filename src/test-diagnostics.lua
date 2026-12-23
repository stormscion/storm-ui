assert(_VERSION=='Lua 5.1')

local now=0
function GetTime()return now end
function CreateFrame()return {SetScript=function(self,key,value)self[key]=value end}end

EpochModsStormscion={}
local E=EpochModsStormscion
dofile('epoch-mods-diagnostics.lua')
local D=E.Diagnostics
assert(not E.CountSample and not D.counts and not D.driver)

assert(D.StartSampling())
local keys={'resourceGeometry','resourceBands','resourceAuraScans','resourcePrediction','resourceTextWrites','resourceLayouts'}
for i,key in ipairs(keys)do
 for _=1,i do E.CountSample(key)end
end
local expected='Resources  1 geometry rebuilds  ·  2 changed bands  ·  3 aura scans  ·  4 prediction queries  ·  5 text writes  ·  6 layout passes'
assert(D.Report():find(expected,1,true))
now=180;D.driver:OnUpdate()
assert(not E.CountSample and not D.driver.OnUpdate and D.Report():find(expected,1,true))
D.ClearReport()
assert(not D.counts and not D.Report():find('changed bands',1,true))
assert(D.StartSampling())
E.CountSample('resourceGeometry')
D.ClearReport()
assert(E.CountSample and D.counts.resourceGeometry==0 and D.counts.resourceLayouts==0)
D.StopSampling()
assert(not E.CountSample and not D.driver.OnUpdate)
print('PASS: Resources counters are active only during opt-in sampling')
