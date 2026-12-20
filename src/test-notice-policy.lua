local E={GroupFrames={}}
EpochModsStormscion=E
local now=0
function GetTime()return now end
local noop=function()end
function CreateFrame()
 return {RegisterEvent=noop,SetScript=function(f,k,v)f[k]=v end}
end
dofile('epoch-mods-notice-policy.lua')
assert(E.ClaimNotice('banner','quest',.6))
assert(not E.ClaimNotice('banner','quest',.6))
assert(E.ClaimNotice('cooldown','quest',.6))
now=.6
assert(E.ClaimNotice('banner','quest',1))
for i=1,126 do assert(E.ClaimNotice('burst',i,1))end
assert(not E.ClaimNotice('banner','quest',1),'old slot eviction erased current claim')
for i=127,256 do assert(E.ClaimNotice('burst',i,1))end
assert(E.ClaimNotice('banner','quest',1),'cache must be bounded')
E.ResetNotices()
assert(E.ClaimNotice('banner','quest',1))
now=0
assert(E.ClaimNotice('banner','quest',1))
