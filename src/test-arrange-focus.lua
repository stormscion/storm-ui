local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
local F=getmetatable(UIParent).__index
function F:EnableMouse(enabled)self.mouse=enabled end
function F:IsMouseEnabled()return self.mouse and 1 or 0 end
function F:EnableMouseWheel(enabled)self.wheel=enabled end
function F:IsMouseWheelEnabled()return self.wheel and 1 or 0 end
local function frame(strata)
 local f=CreateFrame('Frame')
 f.strata=strata;f.level=1
 function f:GetFrameStrata()return self.strata end
 function f:SetFrameStrata(s)self.strata=s end
 function f:SetFrameLevel(l)self.level=l end
 function f:GetFrameLevel()return self.level end
 function f:GetEffectiveScale()return 1 end
 f:SetSize(40,40)
 return f
end
dofile('epoch-mods-combat-movers.lua')
local bag,loot=frame('DIALOG'),frame('DIALOG')
local container=frame('DIALOG')
bag.target,bag.grip=frame('DIALOG'),frame('DIALOG')
loot.target=frame('MEDIUM')
E.Bags={Unified={frame=bag.target,bags={[0]=container}}}
E.TrackLayoutMover(bag,nil,'bags')
E.TrackLayoutMover(loot,nil,'displays')
bag:Fire('OnMouseDown','LeftButton')
assert(bag.strata=='FULLSCREEN'and container.strata=='FULLSCREEN'and bag.grip.strata=='FULLSCREEN')
assert(bag.target.strata=='FULLSCREEN'and loot.strata=='DIALOG')
loot:Fire('OnMouseDown','RightButton')
assert(bag.strata=='DIALOG'and container.strata=='DIALOG'and bag.target.strata=='DIALOG')
assert(loot.strata=='FULLSCREEN'and loot.target.strata=='FULLSCREEN')
bag:SetAlpha(.6);bag:EnableMouse(true);bag:EnableMouseWheel(true);bag.grip:EnableMouse(true)
local hides=0
bag:HookScript('OnHide',function()hides=hides+1 end)
E.SetLayoutMoverFocus(true)
assert(bag:IsVisible()and bag:GetAlpha()==0 and bag:IsMouseEnabled()==0 and bag:IsMouseWheelEnabled()==0)
assert(bag.grip:IsMouseEnabled()==0 and bag.target:GetAlpha()==.18 and container:GetAlpha()==.18)
assert(E.GetSelectedLayoutMover()==loot and loot:GetAlpha()==1)
local late=frame('DIALOG')
late.previewFrame=frame('MEDIUM');late.previewFrame:SetAlpha(.8)
late:Hide();E.TrackLayoutMover(late,nil,'resources')
assert(late:GetAlpha()==1)
late:Show();assert(late:GetAlpha()==0 and late.previewFrame:GetAlpha()==.12)
E.SelectLayoutMover(bag)
assert(bag:GetAlpha()==.6 and bag:IsMouseEnabled()==1 and bag:IsMouseWheelEnabled()==1)
assert(bag.target:GetAlpha()==1 and container:GetAlpha()==1)
assert(bag.grip:IsMouseEnabled()==1 and hides==0 and loot:GetAlpha()==0)
E.SelectLayoutMover(loot)
loot:Hide()
assert(loot.strata=='DIALOG'and loot.target.strata=='MEDIUM')
assert(not E.GetSelectedLayoutMover()and bag:GetAlpha()==.6 and late:GetAlpha()==1)
assert(late:IsMouseEnabled()==0 and bag:IsMouseEnabled()==1 and late.previewFrame:GetAlpha()==.8)
E.SelectLayoutMover(bag);assert(late:GetAlpha()==0 and not loot:IsShown())
E.SetLayoutMoverFocus(false)
assert(late:GetAlpha()==1 and not loot:IsShown()and hides==0)
local driver
bag.centerX,bag.centerY=UIParent:GetWidth()/2,UIParent:GetHeight()/2+11
bag:Fire('OnDragStart')
local guides
for _,f in ipairs(T.frames)do if f.vertical and f.horizontal then guides=f end end
guides:Fire('OnUpdate',.01)
assert(guides.vertical:GetAlpha()==.95 and guides.horizontal:GetAlpha()==.38)
bag.centerY=0;guides:Fire('OnUpdate',.01);assert(guides.horizontal:GetAlpha()==0)
bag:Fire('OnDragStop');assert(not guides:IsShown()and not guides:GetScript('OnUpdate'))
for _,f in ipairs(T.frames)do if f:GetScript('OnUpdate')then driver=f end end
local rects={[bag.target]={100,300,100,300},[late]={130,180,85,95},[loot]={0,70,110,150}}
function E.FrameRectInUI(f)if rects[f]then return unpack(rects[f])end end
local function arrange()
 E.QueueLayoutMoverOrder()
 driver:Fire('OnUpdate',.01)
end
loot:Show();late:EnableMouse(true);late:SetAlpha(.7)
arrange()
assert(late:GetAlpha()==0 and late:IsMouseEnabled()==0 and loot:GetAlpha()==1)
bag.drag={};arrange();assert(loot:GetAlpha()==0)
bag.drag=nil;rects[bag.target]={400,600,100,300};arrange()
assert(late:GetAlpha()==.7 and late:IsMouseEnabled()==1 and loot:GetAlpha()==1)
rects[bag.target]={100,300,100,300};arrange();assert(late:GetAlpha()==0)
bag.target:Hide();arrange()
assert(late:GetAlpha()==.7 and bag:IsShown()and late:IsMouseEnabled()==1)
bag.target:Show();arrange();assert(late:GetAlpha()==0)
bag:Hide();arrange();assert(late:GetAlpha()==.7 and late:IsMouseEnabled()==1)
print('PASS: Arrange selection raises previews and focus temporarily suppresses other wireframes and their input')
