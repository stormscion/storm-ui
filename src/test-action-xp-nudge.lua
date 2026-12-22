local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
local C=E.CPA
dofile('test-arrange-controls-fixture.lua')
local F=getmetatable(UIParent).__index
do
 local ring=CreateFrame('Frame',nil,UIParent)
 local digits=ring:CreateFontString()
 for _,value in ipairs({'4','99','1'})do
  digits:SetText(value);C.CenterLevelDigits(digits,ring)
  local point,parent,relative,x,y=digits:GetPoint()
  assert(point=='CENTER'and parent==ring and relative=='CENTER'and x==.75 and y==-.25)
 end
end
local axes={CENTER={0,0},TOPLEFT={-.5,.5},BOTTOMLEFT={-.5,-.5}}
function F:GetCenter()
 local point,anchor,relative,x,y=self:GetPoint()
 if not anchor then return self.centerX or 500,self.centerY or 400 end
 local ax,ay=anchor:GetCenter()
 local from,to=axes[point],axes[relative]
 local ratio=anchor:GetEffectiveScale()/self:GetEffectiveScale()
 return (ax+to[1]*anchor:GetWidth())*ratio-from[1]*self:GetWidth()+(x or 0),
  (ay+to[2]*anchor:GetHeight())*ratio-from[2]*self:GetHeight()+(y or 0)
end
function F:SetAllPoints(anchor)self:SetPoint('CENTER',anchor,'CENTER')end
for _,method in ipairs({'SetNormalFontObject','SetHighlightFontObject','SetStatusBarTexture',
 'SetStatusBarColor','SetGradientAlpha','SetMinMaxValues','SetValue','SetWordWrap'})do
 F[method]=function()end
end
function F:EnableMouse(value)self.mouse=value end
function F:IsMouseEnabled()return self.mouse end
function F:EnableMouseWheel(value)self.wheel=value end
function F:IsMouseWheelEnabled()return self.wheel end
function F:SetHeight(height)
 if self.height==height then return end
 self.height=height;self:Fire('OnSizeChanged',self:GetWidth(),height)
end
function E.FrameRectInUI(frame)
 if not frame then return end
 local x,y=frame:GetCenter()
 local width,height=frame:GetWidth()/2,frame:GetHeight()/2
 local ratio=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
 return (x-width)*ratio,(x+width)*ratio,(y-height)*ratio,(y+height)*ratio
end
local live={interface={actionLayout={enabled=true,selected=1,snap=true,main={scale=140,position={x=-60,y=-110}}},
 experience={mode=2,anchor='actionBars',scale=130,opacity=60}}}
local function actions()return live.interface.actionLayout.main end
local function xp()return live.interface.experience end
function E.Settings(module)return live[module]end
function E.ModuleEnabled(module)return module=='interface'or module=='actionBars'end
function E.DefaultProfile()end
function E.UpgradeCombatTextSettings()end
function E.OpenConfig()end
function E.GetConfigScale()return 1 end
function E.ConfigWidgets.tip()end
function UnitXP()return 500 end
function UnitXPMax()return 1000 end
function UnitLevel()return 40 end
function GetCursorPosition()return 425,164 end
function RegisterStateDriver()end

UIParent:SetSize(1000,800);UIParent:SetScale(.8)
PlayerFrame=CreateFrame('Frame','PlayerFrame',UIParent)
PlayerFrame:SetSize(180,70);PlayerFrame:SetScale(1.25)
PlayerFrame:SetPoint('CENTER',UIParent,'CENTER',-240,100)
ActionButton1=CreateFrame('Button','ActionButton1',UIParent)
ActionButton1:SetSize(36,36);ActionButton1:SetScale(1.25)
ActionButton1:SetPoint('CENTER',UIParent,'CENTER',40,-180)

local applyActions
E.Interface={RegisterSurfaceApply=function(_,apply)applyActions=apply end,ApplySettings=function()applyActions()end}
C.RegisterModule('interface',E.Interface,{sections={}})
dofile('epoch-mods-profiles.lua')
dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-setup.lua')
dofile('epoch-mods-combat-movers.lua')
dofile('epoch-mods-setup-preview.lua')
dofile('epoch-mods-setup-ui.lua')
dofile('epoch-mods-action-layout.lua')
dofile('epoch-mods-experience.lua')
E.ResolveProfileSettings({characters={Hero=live}},'Hero',live)
E.Interface.ApplySettings()

local S=E.Setup
local function open(feature,label)
 assert(S.StartArrangement(feature))
 for _,frame in ipairs(T.frames)do
  local title=frame.titleText or type(frame.text)=='table'and frame.text
  if title and frame:IsShown()and title:GetText()==label then
   frame:Fire('OnMouseDown','LeftButton')
   assert(E.GetSelectedLayoutMover()==frame)
   return frame
  end
 end
 error('Missing mover for '..label)
end
local function press(key,shift)
 for _,frame in ipairs(T.frames)do
  if frame.parent==S.previewBack and frame:GetScript('OnUpdate')then frame:Fire('OnUpdate')end
 end
 local binding=(shift and 'SHIFT-'or '')..key
 if T.bindings[binding]then
  T.shift=shift
  _G[T.bindings[binding]]:Fire('OnClick','LeftButton')
  T.shift=nil
 end
end
local function near(actual,expected)
 assert(math.abs(actual-expected)<.0001,('Expected %g, got %g'):format(expected,actual))
end
local function position(pos,x,y)
 assert(pos,'Missing draft position');near(pos.x,x);near(pos.y,y)
end
local function screenCenter(frame)
 local x,y=frame:GetCenter();local scale=frame:GetEffectiveScale()
 return x*scale,y*scale
end

local action=open('actionbars','Main action bar')
local x,y=screenCenter(action)
ActionButton1.IsProtected=function()return true end
press('RIGHT');press('UP',true)
assert(actions().custom and actions().scale==140 and not action.previewFrame)
position(actions().position,51,-215)
local mx,my=screenCenter(action)
near(mx,x+.8);near(my,y+8)
action:Fire('OnDragStart')
assert(action.drag)
press('RIGHT');action:nudge(8,8)
assert(not T.bindings.RIGHT);position(actions().position,51,-215)
action:Fire('OnDragStop')
assert(not action.drag)
local before=actions().position
action.gridGrip:Fire('OnDragStart')
assert(action.drag)
press('UP');action:nudge(8,8)
assert(not T.bindings.UP and actions().position==before)
action.gridGrip:Fire('OnDragStop')
assert(not action.drag)
T.combat=true;action:nudge(8,8)
assert(actions().position==before)
T.combat=false
assert(S.Cancel(false)and not actions().custom and not action:IsShown())
position(actions().position,-60,-110)
assert(ActionButton1:GetScale()==1.25)
near(screenCenter(ActionButton1),x)
action=open('actionbars','Main action bar')
press('LEFT',true)
assert(S.Finish()and not action:IsShown())
position(actions().position,40,-225)

local compact=open('experience','Experience bar')
local bar=assert(compact.previewFrame)
assert(bar~=compact and bar:GetAlpha()==.6)
assert(E.Interface.SetAllActionMovers(true))
E.SelectLayoutMover(action);E.SetLayoutMoverFocus(true)
near(bar:GetAlpha(),.09);near(ActionButton1:GetAlpha(),1)
for _,frame in ipairs(T.frames)do
 if frame.events.PLAYER_XP_UPDATE then frame:Fire('OnEvent','PLAYER_XP_UPDATE','player')end
end
near(bar:GetAlpha(),.09)
E.SetLayoutMoverFocus(false);near(bar:GetAlpha(),.6)
E.SelectLayoutMover(compact)
local bx,by=screenCenter(bar)
assert(not xp().position)
press('DOWN');press('RIGHT',true)
local movedX,movedY=screenCenter(bar)
near(movedX,bx+8);near(movedY,by-.8)
assert(xp().anchor=='actionBars' and xp().scale==130 and not xp().readoutPosition)
compact:Fire('OnDragStart')
assert(action:GetAlpha()==0)
local barPosition=xp().position
press('RIGHT');compact:nudge(8,8)
assert(compact.drag and bar.nativeMoving and xp().position==barPosition and not T.bindings.RIGHT)
compact:Fire('OnDragStop');assert(action:GetAlpha()==1)
E.Interface.LockActionMovers()
compact:Fire('OnDragStart')
assert(S.Cancel(false)and not compact.drag and not bar.nativeMoving and not xp().position and not compact.previewFrame)
movedX,movedY=screenCenter(bar)
near(movedX,bx);near(movedY,by)

xp().mode=3;E.Interface.ApplySettings()
local readoutMover=open('experience','Experience readout')
local readout=assert(readoutMover.previewFrame)
assert(readout~=bar and readout:GetParent()==PlayerFrame)
local rx,ry=screenCenter(readout)
press('LEFT');press('UP',true)
movedX,movedY=screenCenter(readout)
near(movedX,rx-.8);near(movedY,ry+8)
assert(not xp().position)
local readoutPosition=xp().readoutPosition
readoutMover:Fire('OnDragStart')
assert(readoutMover.drag and readout.nativeMoving)
T.combat=true;readoutMover:nudge(8,8);readoutMover:Fire('OnDragStop')
assert(xp().readoutPosition==readoutPosition and not readoutMover.drag and not readout.nativeMoving)
T.combat=false
press('RIGHT');assert(S.Finish()and not readoutMover:IsShown())
movedX,movedY=screenCenter(readout)
near(movedX,rx);near(movedY,ry+8)
ReputationWatchBar=CreateFrame('Frame',nil,UIParent)
ReputationWatchBar:SetAlpha(.8);ReputationWatchBar:EnableMouse(true)
for _,mode in ipairs({1,3,2})do
 xp().mode=mode;xp().hideReputation=true;E.Interface.ApplySettings()
 assert(ReputationWatchBar:GetAlpha()==0)
 xp().hideReputation=false;E.Interface.ApplySettings()
 assert(ReputationWatchBar:GetAlpha()==.8)
end
assert(#T.messages==0,table.concat(T.messages,'\n'))
print('PASS: action bar and XP Arrange arrows, scale, draft, drag and combat')
