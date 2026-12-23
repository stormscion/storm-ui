local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
dofile('test-arrange-controls-fixture.lua')
local cfg={enabled=true}
E.Settings=function(module)assert(module=='questing');return cfg end
E.Setup={active=true,moves={},ShowPreviewBack=function()end,Enabled=function(module)
 return module=='questing'and cfg.enabled
end}
local S=E.Setup
function S.ClosePreviews(keepArrangement)
 S.ClearHandles();S.EndLayout(keepArrangement)
end

UIParent:SetScale(.8)
WatchFrame=CreateFrame('Frame','WatchFrame',UIParent)
local watchTop=540
E.FrameRectInUI=function(frame)
 if frame==WatchFrame then return 900,1200,410,watchTop end
end
local cursorX,cursorY=0,0
function GetCursorPosition()return cursorX,cursorY end
local function assertOffset(frame,x,y)
 local point,parent,anchor,px,py=frame:GetPoint(1)
 assert(point=='TOP'and parent==UIParent and anchor=='TOP')
 assert(math.abs(px*frame:GetScale()-x)<.001 and math.abs(py*frame:GetScale()-y)<.001)
end

dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-combat-movers.lua')
dofile('epoch-mods-notice-policy.lua')
dofile('epoch-mods-progress-banners.lua')
dofile('epoch-mods-setup-preview.lua')
local B=E.ProgressBanners

assert(S.Arrange())
local sample,handle=next(S.handles)
assert(handle and handle:IsShown()and handle.grip:IsShown())
assert(handle.label:GetText()=='Quest completion banner')
assert(sample:IsShown()and sample.heading:GetText()=='Quest complete'and sample.title:GetText()~='')
assert(sample:GetAlpha()==1 and not sample:GetScript('OnUpdate')and not StormUIProgressBanner)
assert(sample:GetWidth()==286 and sample:GetHeight()==44 and not cfg.completionBannerLayout)
assertOffset(sample,0,-180)

handle:Fire('OnMouseUp','LeftButton')
local menu=S.visibilityMenu
assert(menu:IsShown()and menu.owner==handle)
local module,section=menu.openSettings:Fire('OnClick')
assert(module=='questing'and section=='quest_context')
local function edit(key,value)
 local box=menu.inputs[key].box
 assert(box:IsShown())
 box:SetText(tostring(value));box:Fire('OnEnterPressed')
end
edit('scale',125);edit('width',360);edit('height',70)
assert(sample:GetScale()==1.25 and sample:GetWidth()==360 and sample:GetHeight()==70)
assertOffset(sample,0,-180)
edit('width',999);assert(sample:GetWidth()==640)
edit('height',1);assert(sample:GetHeight()==44)
edit('width',360);edit('height',70)

handle:Fire('OnDragStart')
sample:SetPoint('CENTER',UIParent,'CENTER',80,-16)
cursorX,cursorY=80,-16
handle:Fire('OnDragStop')
assertOffset(sample,100,-200)
handle:Fire('OnMouseWheel',1)
assert(sample:GetScale()==1.3)
handle.grip:Fire('OnDragStart');cursorX=cursorX+32
handle:Fire('OnUpdate');assert(sample:GetScale()>1.3)
handle.grip:Fire('OnDragStop');assert(sample:GetScale()==cfg.completionBannerLayout.scale/100)
assertOffset(sample,100,-200)

B.Show('quest','Quest complete','The Road Home')
B.Show('quest','Quest complete','The Road Home')
local live=StormUIProgressBanner
assert(live:IsShown()and live.title:GetText()=='The Road Home'and live.title~=sample.title)
assert(live:GetScale()==sample:GetScale()and live:GetWidth()==360 and live:GetHeight()==70)
assertOffset(live,100,-200)
B.Show('reputation','Reputation rank gained','Friendly')
E.ReducedMotion=function()return true end
live:Fire('OnUpdate')
assert(live:GetAlpha()==1 and live:IsShown())
B.Show('nearby','Rare nearby','Rare creature','rare')
watchTop=500
local function nextNotice()T.clock=T.clock+6;live:Fire('OnUpdate')end
nextNotice()
assert(live.kind=='reputation'and live:GetScale()==1 and live:GetWidth()==286 and live:GetHeight()==44)
assertOffset(live,0,-220)
nextNotice()
assert(live.kind=='nearby'and live.edges[1][1].gradient[2]==B.NearbyColors.rare[1])
assertOffset(live,0,-220)

assert(S.SetArrangementFilter('combatText'))
assert(not sample:IsShown()and not handle:IsShown()and not menu:IsShown()and live:IsShown())
nextNotice();assert(not live:IsShown())
assert(S.SetArrangementFilter('storm'))
assert(sample:IsShown()and handle:IsShown())
assertOffset(sample,100,-200)
handle:Fire('OnMouseUp','LeftButton');menu.reset:Fire('OnClick')
assert(not cfg.completionBannerLayout and sample:GetScale()==1 and sample:GetWidth()==286 and sample:GetHeight()==44)
assertOffset(sample,0,-220)

handle:Fire('OnMouseUp','RightButton')
assert(cfg.completionNotice==false and handle.label:GetText()=='Quest completion banner (hidden)')
S.ClosePreviews()
assert(not sample:IsShown()and not handle:IsShown())
assert(S.Arrange('questing')and sample:IsShown()and handle.layoutHidden)
T.combat=true
S.ClosePreviews()
assert(not sample:IsShown()and not B.PreviewQuest(true))
T.combat=false;S.ClearHandles()
cfg.enabled=false
assert(S.Arrange()and not sample:IsShown())

print('PASS: quest banner wireframe, floating size edits, drag and scale, live queue, and preview cleanup')
