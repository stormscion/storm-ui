local id,locked,value=1,false,100
function wipe(t)for k in pairs(t)do t[k]=nil end end
EpochModsStormscion={Profiles={LayoutContext=function()return id end,
 LayoutEditStatus=function(context)return context==id and not locked,'busy'end}}
dofile('epoch-mods-session-review.lua')
local R=EpochModsStormscion.SessionReview
local function read()return value end
local function write(v)value=v end
local function edit(v,token)
 local before=value;write(v);R.Edit('scale','Scale',before,v,read,write,token)
end
local t={}
for i=101,130 do edit(i,t)end
assert(#R.visual==1 and R.visual[1].before==100 and R.visual[1].after==130)
locked=true;assert(not R.Revert(R.visual[1]));locked=false
local first=R.visual[1]
edit(132);assert(not R.Revert(first))
assert(R.Revert(R.visual[2])and value==130)
assert(R.Revert(first)and value==100)
edit(110,t);edit(100,t);assert(#R.visual==0)
for i=1,20 do edit(i)end
assert(#R.visual==10)
write(33);assert(not R.Revert(R.visual[10])and value==33)
id=2;assert(not R.Revert(R.visual[10])and #R.visual==0)
local E=EpochModsStormscion
local T=dofile('test-storm-gear-rack-fixture.lua')
local window,buttons=nil,{}
E.CPA={SetPanelAppearance=function()end,RegisterEscapeWindow=function(frame)window=frame end}
E.GetConfigScale=function()return .9 end
local methods=getmetatable(UIParent).__index
function methods:SetWordWrap()end
function methods:Raise()end
E.ConfigWidgets={text=function(parent,text)
 local f=parent:CreateFontString();f:SetText(text);return f
end,button=function(parent,label,_,click)
 local f=CreateFrame('Button',nil,parent);f:SetScript('OnClick',click);buttons[label]=f;return f
end}
R.Open('visual')
local total=#T.frames
for i=1,20 do
 window:Hide()
 R.Loot('Item '..i,nil,i)
 R.Open('loot')
 assert(not buttons['Revert latest']:IsShown()and window.offset==0)
end
assert(#T.frames==total and window:GetEffectiveScale()==.9)
buttons.Next:Fire('OnClick');assert(window.offset==8)
window:Fire('OnMouseWheel',1);assert(window.offset==7)
R.ClearLoot();assert(not window:IsShown()and #R.loot==0)
R.Open('visual')
edit(88,t);assert(buttons['Revert latest']:IsShown())
edit(33,t);assert(not buttons['Revert latest']:IsShown())
edit(95)
buttons['Revert latest']:Fire('OnClick')
assert(value==33 and #R.visual==0)
print('PASS: bounded session edits, gesture coalescing, stale values and profile isolation')
