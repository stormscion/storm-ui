local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
local F=getmetatable(UIParent).__index
function F:GetEffectiveScale()return (self.scale or 1)*(self.parent and self.parent:GetEffectiveScale()or 1)end
function E.CastBudgetEntries()end
E.ResourceConfigUI={}
function E.ResourceConfigUI.Text(parent,label)
 local text=parent:CreateFontString();text:SetText(label);return text
end
local queued=0
function E.QueueLayoutMoverOrder()queued=queued+1 end
function E.PaintMover()end
function E.TrackLayoutMover(frame)
 assert(frame:GetScript('OnDragStart') and frame:GetScript('OnDragStop') and frame:GetScript('OnHide'))
 assert(frame.gridGrip:GetScript('OnDragStart') and frame.gridGrip:GetScript('OnDragStop'))
end
function GetCursorPosition()return 0,0 end

local saved={enabled=true,order={'incoming'},areas={incoming={name='Incoming',x=-80.5,y=15,scale=150}}}
local settings=E.CPA.Copy(saved)
function E.Settings(module)assert(module=='combatText');return settings end
UIParent:SetScale(.8)
dofile('epoch-mods-scroll-model.lua')
dofile('epoch-mods-scroll-render.lua')
dofile('epoch-mods-scroll-editor.lua')
local M=E.CombatText
local preview=CreateFrame('Frame',nil,UIParent)
M.areas.incoming={frame=preview}
function M.ApplySettings()M.UpdateAreas(M.Config());M.SyncEditor()end
assert(M.SetUnlocked(true,false))
local guide
for _,frame in ipairs(T.frames)do if frame.areaID=='incoming'then guide=frame;break end end
assert(guide and guide:IsShown())
local area=M.Area(settings,'incoming')
local function near(value,expected)assert(math.abs(value-expected)<1e-8,('%s ~= %s'):format(value,expected))end
local scale=guide:GetEffectiveScale()
local x,y=guide.point[4],guide.point[5]
guide:nudge(.8,-8)
near((guide.point[4]-x)*scale,.8);near((guide.point[5]-y)*scale,-8)
near(preview.point[4],guide.point[4]);near(preview.point[5],guide.point[5])
guide:nudge(.2,0);guide:nudge(.2,0)
near(area.x,-79);near(area.y,5)
assert(area.scale==150 and saved.areas.incoming.x==-80.5 and queued==3)

guide:Fire('OnDragStart');assert(guide.dragging=='move')
guide:nudge(8,8)
near(area.x,-79);near(area.y,5)
guide:Hide();M.SyncEditor()
guide.gridGrip:Fire('OnDragStart');assert(guide.dragging=='resize')
guide:nudge(8,8)
near(area.x,-79);near(area.y,5)
guide:Hide();M.SyncEditor()
T.combat=true
guide:nudge(8,8)
near(area.x,-79);near(area.y,5)
T.combat=false
assert(M.SetUnlocked(false))
guide:nudge(8,8)
near(area.x,-79);near(area.y,5)
assert(queued==3)

settings.order={'outgoing'}
settings.areas={outgoing={name='Outgoing',x=30,y=20,scale=75}}
M.ApplySettings()
guide:nudge(8,8)
assert(M.SetUnlocked(true,false)and guide.areaID=='outgoing')
guide:nudge(-8,.8)
near(settings.areas.outgoing.x,20);near(settings.areas.outgoing.y,21)
near(area.x,-79);assert(queued==4)
print('PASS: scroll nudge at non-default scales, preview position, draft, drag/resize and combat guards, and reuse')
