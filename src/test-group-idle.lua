local now,passes,updates=0,0,0
local G={ShowsMissing=function()passes=passes+1;return false end,
 PaintTimerPresentation=function()updates=updates+1 end,
 PaintHotStrip=function()updates=updates+1 end}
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
run(1);local start=passes;run(10);assert(passes==start+10)
cache[1].hotKey=nil;cache[1].hotExpiry=now+.14
run(1);start=passes
G.Paint=function(_,m)m.hotExpiry=nil end
run(3);assert(not cache[1].hotExpiry and passes>start)
print('PASS: active HoT strips and aura deadlines still wake raid painting')
