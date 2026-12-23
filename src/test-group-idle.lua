local now,passes,updates,strips=0,0,0,0
local G={ShowsMissing=function()passes=passes+1;return false end,
 PaintTimerPresentation=function()updates=updates+1 end,
 PaintHotStrip=function()updates=updates+1;strips=strips+1 end}
EpochModsStormscion={GroupFrames=G}
function CreateFrame()return {SetScript=function()end}end
function GetTime()return now end
dofile('epoch-mods-group-frames-runtime.lua')
local visible,cache={},{}
local bindings={visible=visible,cache=cache,cfg={fadeOutOfRange=false,raid={}},context='raid'}
for i=1,100 do
 local key=debug.getupvalue(G.Tick,i)
 if not key then break end
 if bindings[key]then debug.setupvalue(G.Tick,i,bindings[key])end
end
for i=1,40 do visible[i]={{tile={}}};cache[i]={unit='raid'..i,hot={}} end
local function run(n)
 for i=1,n do now=now+.051;G.Tick()end
end
run(200)
assert(passes==25 and updates==1000)
print('Idle raid: '..passes..' full passes over 40 units in 200 eligible paint ticks')
cache[1].hotKey=1;visible[1][1].tile.hotAura={}
cache[1].hotExpiry=now+11
local start=passes
run(200)
assert(passes-start==25 and strips==200,'only the active strip advances between range checks')
print('One active HoT in 40-player raid: '..(passes-start)..' full passes, '..strips..' strip paints')
G.Paint=function(tile,m)m.hotExpiry=nil;m.hotKey=nil;tile.hotAura=nil end
run(15);assert(cache[1].hotExpiry)
run(1);assert(not cache[1].hotExpiry and not visible[1][1].tile.hotAura)
local last=strips;run(10);assert(strips==last,'expired strip remained scheduled')
cache[2].hotKey=2;cache[2].hotExpiry=now+3
visible[2][1].tile.hotAura={}
run(8);assert(strips>last)
local before=strips
for i=1,40 do visible[i]=nil end
-- The driver in this fixture has no visibility state. Stop it explicitly.
for i=1,100 do
 local key=debug.getupvalue(G.Tick,i)
 if key=='tick'then debug.setupvalue(G.Tick,i,function()end);break end
end
run(1);visible[3]={{tile={}}};run(2)
assert(strips==before,'a detached roster retained a moving tile')
print('PASS: active HoT strips and aura deadlines still wake raid painting')
