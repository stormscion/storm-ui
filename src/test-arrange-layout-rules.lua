local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
dofile('test-arrange-controls-fixture.lua')
local F=getmetatable(UIParent).__index

local function allowed(frame)
 assert(not(T.combat and frame.protected),'protected mutation in combat: '..tostring(frame:GetName()))
end
local function depends(frame,target,seen)
 if not frame then return false end
 if frame==target then return true end
 if seen[frame]then return false end
 seen[frame]=true
 local relative=frame.point and frame.point[2]
 if type(relative)=='string'then relative=_G[relative]end
 return depends(frame.parent,target,seen)or depends(relative,target,seen)
end
function F:SetPoint(point,relative,other,x,y)
 allowed(self)
 local anchor=type(relative)=='string'and _G[relative]or relative
 assert(not depends(anchor,self,{}),'cyclic anchor: '..tostring(self:GetName()))
 self.point={point,relative,other,x,y}
end
function F:ClearAllPoints()allowed(self);self.point=nil end
function F:SetSize(w,h)allowed(self);self.width,self.height=w,h end
function F:SetScale(scale)allowed(self);self.scale=scale end
function F:SetAlpha(alpha)allowed(self);self.alpha=alpha end
function F:SetParent(parent)allowed(self);self.parent=parent end
function F:EnableMouse(value)allowed(self);self.mouse=value end
function F:EnableMouseWheel(value)allowed(self);self.wheel=value end
function F:IsProtected()return self.protected and 1 or 0 end
function F:IsMouseEnabled()return self.mouse end
function F:IsMouseWheelEnabled()return self.wheel end
function F:SetNormalFontObject()end
function F:SetHighlightFontObject()end
function F:SetAllPoints(other)self.allPoints=other end
function F:GetChildren()
 local children={}
 for _,frame in ipairs(T.frames)do
  if frame.parent==self and frame.kind~='Texture'and frame.kind~='FontString'then children[#children+1]=frame end
 end
 return unpack(children)
end
local function anchorOffset(frame,point)
 local x=point:find('LEFT')and -.5 or point:find('RIGHT')and .5 or 0
 local y=point:find('BOTTOM')and -.5 or point:find('TOP')and .5 or 0
 return frame:GetWidth()*x,frame:GetHeight()*y
end
function F:GetCenter()
 if self.allPoints then
  local x,y=self.allPoints:GetCenter()
  local scale=self.allPoints:GetEffectiveScale()/self:GetEffectiveScale()
  return x*scale,y*scale
 end
 local point,parent,relative,x,y=self:GetPoint(1)
 if not point then return self.centerX,self.centerY end
 if type(parent)=='string'then parent=_G[parent]end
 parent=parent or self.parent
 if not parent then return self.centerX,self.centerY end
 local px,py=parent:GetCenter()
 if not px then return end
 local scale=parent:GetEffectiveScale()/self:GetEffectiveScale()
 local ax,ay=anchorOffset(parent,relative or point)
 local ox,oy=anchorOffset(self,point)
 return (px+ax)*scale+(x or 0)-ox,(py+ay)*scale+(y or 0)-oy
end
function E.FrameRectInUI(frame)
 if frame.allPoints then return E.FrameRectInUI(frame.allPoints)end
 local x,y=frame:GetCenter()
 if not x then return end
 local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local halfW,halfH=frame:GetWidth()*scale/2,frame:GetHeight()*scale/2
 return x*scale-halfW,x*scale+halfW,y*scale-halfH,y*scale+halfH
end
function hooksecurefunc(frame,method,callback)
 local original=frame[method]
 frame[method]=function(self,...)
  original(self,...);callback(self,...)
 end
end
function UnitExists(unit)assert(unit=='target');return T.hasTarget and 1 or 0 end
function GetNumPartyMembers()return T.party or 0 end
function GetNumRaidMembers()return T.raid or 0 end

local cursorX,cursorY=0,0
function GetCursorPosition()return cursorX,cursorY end
UIParent:SetScale(.8);UIParent:SetSize(1000,800);UIParent.centerX,UIParent.centerY=500,400
local function native(name,parent,x,y,scale,locked)
 local frame=CreateFrame('Frame',name,parent)
 frame:SetSize(100,40);frame:SetScale(scale or 1);frame:SetPoint('CENTER',parent,'CENTER',x,y)
 frame:EnableMouse(true);frame:EnableMouseWheel(true);frame.protected=locked
 return frame
end
local player=native('PlayerFrame',UIParent,-170,-80,.8,true)
local target=native('TargetFrame',UIParent,120,70,1.2,true)
local focus=native('FocusFrame',UIParent,20,-180,1.1,true)
local errors=native('UIErrorsFrame',UIParent,0,220)
local errorChild=native(nil,errors,0,0)
local pet=native('PetFrame',player,0,-35)
local cast=native('CastingBarFrame',UIParent,30,0)
local protectedChild=native(nil,cast,0,0,1,true)
errors:SetAlpha(.65);target:SetAlpha(.8)

local interface={}
local profile={interface=interface}
E.Settings=function(module)return profile[module]end
E.ConfigWidgets.tip=function(frame,tip)frame.tip=tip end
local checkbox=E.ConfigWidgets.checkbox
function E.ConfigWidgets.checkbox(parent,caption,y,checked,callback)
 return checkbox(parent,caption,y,checked,function(self)callback(self:GetChecked())end)
end
E.GetConfigScale=function()return 1 end
E.OpenConfig=function()end
E.ModuleEnabled=function()return false end
E.Interface={ApplySettings=function()end}
E.Profiles={BeginSetup=function()return true end,Info=function()end,SetupRequired=function()return false end,
 SetupValues=function()return profile end,
 CommitSetup=function()E.NativeLayout.Apply();return true end,
 CancelSetup=function()E.NativeLayout.Apply()end}
local menu
function E.ResourceChoiceMenu(_,choices,selected,choose)menu={choices=choices,selected=selected,choose=choose}end

dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-setup.lua')
dofile('epoch-mods-combat-movers.lua')
dofile('epoch-mods-native-layout.lua')
dofile('epoch-mods-setup-preview.lua')
dofile('epoch-mods-setup-ui.lua')
local S,N=E.Setup,E.NativeLayout
local driver
for _,frame in ipairs(T.frames)do if frame.events.DISPLAY_SIZE_CHANGED then driver=frame end end
local function event(name)assert(driver.events[name]);driver:Fire('OnEvent',name)end
local function anchor(frame)return select(2,frame:GetPoint(1))end
local function closeEnough(value,expected)assert(math.abs(value-expected)<.00001,('%g ~= %g'):format(value,expected))end
local function centerX(frame)
 local left,right=E.FrameRectInUI(frame)
 return (left+right)/2
end
local function start()
 assert(S.StartArrangement());assert(S.SetArrangementFilter('native'))
end
local function selectMover(name)
 for _,h in pairs(S.handles)do
  if h.nativeName==name then
   h:Fire('OnMouseDown','LeftButton')
   assert(S.previewBack.layoutOptions:IsShown()and S.previewBack:GetHeight()==84)
   S.previewBack.layoutOptions:Fire('OnClick')
   assert(S.layoutTools:IsShown()and S.layoutTools.owner==h)
   return h
  end
 end
 error('missing mover '..name)
end
local function includes(value)
 for _,choice in ipairs(menu.choices)do if choice.value==value then return true end end
end
local function choose(button,value)
 button:Fire('OnClick');assert(includes(value),tostring(value));menu.choose(value)
end

start()
local h=selectMover('PlayerFrame')
local options=S.layoutTools
local targetMover
for _,other in pairs(S.handles)do if other.nativeName=='TargetFrame'then targetMover=other end end
choose(options.referenceChoice,targetMover)
local left,right,bottom,top=E.FrameRectInUI(player)
local targetLeft,targetRight,targetBottom,targetTop=E.FrameRectInUI(target)
local deltas={left={(targetLeft-left)*.8,0},right={(targetRight-right)*.8,0},
 top={0,(targetTop-top)*.8},bottom={0,(targetBottom-bottom)*.8},
 centerX={(targetLeft+targetRight-left-right)*.4,0},centerY={0,(targetBottom+targetTop-bottom-top)*.4}}
for axis,delta in pairs(deltas)do
 local dx,dy=E.LayoutAlignOffset(h,targetMover,axis)
 closeEnough(dx,delta[1]);closeEnough(dy,delta[2])
end
choose(options.align,'left');closeEnough(E.FrameRectInUI(player),targetLeft)
choose(options.referenceChoice,false);choose(options.align,'centerY')
local _,_,b,t=E.FrameRectInUI(player);closeEnough((b+t)/2,400)
assert(S.Cancel(false)and not N.Get('PlayerFrame'))
closeEnough(E.FrameRectInUI(player),left)

start();h=selectMover('PlayerFrame')
local initial=centerX(player)
choose(options.attach,'FocusFrame')
assert(anchor(player)==focus and not N.Get('PlayerFrame'));closeEnough(centerX(player),initial)
local targetH=selectMover('TargetFrame')
choose(options.attach,'PlayerFrame')
assert(anchor(target)==player)
selectMover('FocusFrame')
options.attach:Fire('OnClick')
assert(not includes('FocusFrame')and not includes('TargetFrame')and not includes('PlayerFrame'))
assert(not S.SetMoverAttachment(options.owner,'TargetFrame'))
local before=centerX(target)
choose(options.align,'centerX');assert(centerX(target)~=before)
closeEnough(centerX(targetH.target),centerX(target))
local aligned=centerX(target)
targetH:nudge(8,0);closeEnough(centerX(target),aligned+10)
targetH:Fire('OnDragStart');cursorX=16;targetH:Fire('OnUpdate');targetH:Fire('OnDragStop')
closeEnough(centerX(target),aligned+30)
targetH:Fire('OnDragStart');cursorX=40;targetH:Fire('OnUpdate')
assert(S.SetArrangementFilter('storm'));closeEnough(centerX(target),aligned+30)
assert(S.Finish())
assert(N.Get('TargetFrame').attachment.target=='PlayerFrame'and N.Get('PlayerFrame').attachment.target=='FocusFrame')
assert(anchor(target)==player and anchor(player)==focus)
local focusLayout=N.Get('FocusFrame')
local lastTarget=centerX(target)
focusLayout.x=focusLayout.x+30;event('DISPLAY_SIZE_CHANGED')
closeEnough(centerX(target),lastTarget+30)

start();selectMover('TargetFrame');local attachedX=centerX(target)
choose(options.attach,false);assert(anchor(target)==UIParent);closeEnough(centerX(target),attachedX)
assert(S.Cancel(false)and anchor(target)==player)
start();selectMover('TargetFrame');choose(options.attach,false);assert(S.Finish())
assert(N.Get('TargetFrame').attachment==nil and anchor(target)==UIParent)

start();selectMover('TargetFrame')
options.visibility:Fire('OnClick');assert(not includes('combat')and includes('target'))
choose(options.visibility,'target')
assert(target:GetAlpha()==0 and not target:IsMouseEnabled()and target:IsShown())
assert(S.Finish()and N.Get('TargetFrame').visibilityRule=='target')
T.hasTarget=true;event('PLAYER_TARGET_CHANGED')
assert(target:GetAlpha()==.8 and target:IsMouseEnabled()and target:IsMouseWheelEnabled())
N.Get('TargetFrame').hidden=true;N.Apply();event('PLAYER_TARGET_CHANGED')
assert(target:GetAlpha()==0 and not target:IsMouseEnabled())
N.Get('TargetFrame').hidden=nil;N.Apply()
T.combat=true;event('PLAYER_REGEN_DISABLED')
T.hasTarget=false;event('PLAYER_TARGET_CHANGED');assert(target:GetAlpha()==.8 and target:IsMouseEnabled())
T.combat=false;event('PLAYER_REGEN_ENABLED');assert(target:GetAlpha()==0 and not target:IsMouseEnabled())
target:Hide();T.hasTarget=true;event('PLAYER_TARGET_CHANGED');assert(not target:IsShown()and target:GetAlpha()==.8)
target:Show()

start();selectMover('CastingBarFrame');options.visibility:Fire('OnClick')
assert(not includes('combat')and protectedChild:IsMouseEnabled())
choose(options.visibility,'noTarget')
assert(cast:GetAlpha()==0 and not protectedChild:IsMouseEnabled())
selectMover('UIErrorsFrame');choose(options.visibility,'combat')
assert(errors:GetAlpha()==0 and not errors:IsMouseEnabled()and not errorChild:IsMouseWheelEnabled())
errors:SetAlpha(1);assert(errors:GetAlpha()==0)
assert(S.Finish()and N.Get('UIErrorsFrame').visibilityRule=='combat')
T.combat=true;event('PLAYER_REGEN_DISABLED')
assert(errors:GetAlpha()==.65 and errors:IsMouseEnabled()and errorChild:IsMouseWheelEnabled())
T.hasTarget=false;event('PLAYER_TARGET_CHANGED')
assert(cast:GetAlpha()==0 and not protectedChild:IsMouseEnabled())
T.combat=false;event('PLAYER_REGEN_ENABLED');assert(errors:GetAlpha()==0 and not errorChild:IsMouseEnabled())
assert(cast:GetAlpha()==1 and protectedChild:IsMouseEnabled())
T.hasTarget=true;event('PLAYER_TARGET_CHANGED')

start();selectMover('UIErrorsFrame');choose(options.visibility,'solo');assert(errors:GetAlpha()==.65)
T.party=1;event('PARTY_MEMBERS_CHANGED');assert(errors:GetAlpha()==0)
T.party=0;T.raid=10;event('RAID_ROSTER_UPDATE');assert(errors:GetAlpha()==0)
S.ClosePreviews();assert(S.Arrange()and S.SetArrangementFilter('native')and errors:GetAlpha()==0)
local playerAttachment=N.Get('PlayerFrame').attachment.target
selectMover('PlayerFrame');choose(options.attach,false);assert(anchor(player)==UIParent)
T.combat=true;event('PLAYER_REGEN_DISABLED');S.driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
assert(not S.active and not options:IsShown()and N.Get('UIErrorsFrame').visibilityRule=='combat')
assert(errors:GetAlpha()==.65 and N.Get('PlayerFrame').attachment.target==playerAttachment)
T.combat=false;event('PLAYER_REGEN_ENABLED');S.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
assert(anchor(player)==focus and errors:GetAlpha()==0)

start();selectMover('UIErrorsFrame');choose(options.visibility,false)
assert(S.Finish()and not N.Get('UIErrorsFrame'))
assert(errors:GetAlpha()==.65 and errors:IsMouseEnabled()and errorChild:IsMouseWheelEnabled())

local function link(name,to,x)
 N.Set(name,{x=x or 0,y=0,attachment={target=to,x=15,y=-5}})
end
link('PlayerFrame','TargetFrame');link('TargetFrame','FocusFrame');link('FocusFrame','PlayerFrame')
event('PLAYER_ENTERING_WORLD');assert(anchor(player)==UIParent and anchor(target)==UIParent and anchor(focus)==UIParent)
link('TargetFrame','TargetFrame');link('PlayerFrame','NotAFrame',12);N.Apply()
assert(anchor(target)==UIParent and anchor(player)==UIParent);closeEnough(centerX(player),512)
link('PlayerFrame','FocusFrame');N.Set('FocusFrame',nil);N.Apply();assert(anchor(player)==focus)
FocusFrame=nil;N.Apply();assert(anchor(player)==UIParent)
FocusFrame=focus;N.Apply();assert(anchor(player)==focus)
N.Set('PlayerFrame',nil);N.Apply()
local bridge=native(nil,pet,0,0)
focus:ClearAllPoints();focus:SetPoint('CENTER',bridge,'CENTER',0,0)
assert(not N.CanAttach('PlayerFrame','FocusFrame'))
link('PlayerFrame','FocusFrame');N.Apply();assert(anchor(player)==UIParent and anchor(focus)==bridge)
N.Set('PlayerFrame',{attachment={target='FocusFrame',x=0/0,y=0}})
N.Set('TargetFrame',{visibilityRule='combat'})
N.Apply();assert(anchor(player)==UIParent and target:GetAlpha()==.8)
MovAny={frameOptions={FocusFrame={pos={'CENTER','UIParent','CENTER',0,0}}}}
assert(not N.CanAttach('UIErrorsFrame','FocusFrame')and not N.CanAttachFrame('FocusFrame'))
MovAny=nil

-- A stock anchor can become unsafe while its frame is using a custom anchor.
focus:ClearAllPoints();focus:SetPoint('CENTER',UIParent,'CENTER',0,0)
N.Set('PlayerFrame',nil);N.Apply()
player:ClearAllPoints();player:SetPoint('CENTER',focus,'CENTER',5,0)
link('PlayerFrame','UIErrorsFrame');N.Apply();assert(anchor(player)==errors)
focus:ClearAllPoints();focus:SetPoint('CENTER',player,'CENTER',0,0)
N.Set('PlayerFrame',nil);N.Apply();assert(anchor(player)==UIParent and anchor(focus)==player)

local combo=native('ComboFrame',UIParent,0,0,.6,true)
combo:SetSize(256,32);combo:EnableMouse(false);combo:SetAlpha(.6)
combo:ClearAllPoints();combo:SetPoint('TOPRIGHT',target,'TOPRIGHT',-44,-9)
local points={}
for i,offset in ipairs({{0,0},{7,4},{5,2},{2,1},{0,1}})do
 local point=native('ComboPoint'..i,combo,0,0)
 point:SetSize(i==5 and 15 or 12,i==5 and 18 or 12)
 point:ClearAllPoints();points[i]=point
 if i==1 then point:SetPoint('TOPRIGHT',combo,'TOPRIGHT',0,0)
 else point:SetPoint('TOP',points[i-1],'BOTTOM',unpack(offset))end
end
local function effectiveAlpha(frame)
 local parent=frame:GetParent()
 return frame:GetAlpha()*(parent and effectiveAlpha(parent)or 1)
end
local function centerDistance(frame,owner)
 local x,y=frame:GetCenter();local px,py=owner:GetCenter()
 local relative=frame:GetEffectiveScale()/owner:GetEffectiveScale()
 return x*relative-px,y*relative-py
end
N.Set('TargetFrame',{x=-170,y=45,scale=1.25,alpha=.65})
N.Set('ComboFrame',{x=420,y=-290,scale=1.9,alpha=.2})
N.Apply()
local host=combo:GetParent()
assert(host:GetParent()==target and not N.Get('ComboFrame')and not N.Get('TargetFrame').comboPoints)
assert(anchor(combo)==target and combo:GetPoint(1)=='TOPRIGHT'and anchor(points[5])==points[4])
closeEnough(combo:GetEffectiveScale(),target:GetEffectiveScale());closeEnough(effectiveAlpha(combo),.65*.6)

-- Preserve complete local offsets and explicit Hide, including legacy aliases.
N.Set('ComboFrame',{x=440,y=300,scale=.25,parentOffsetX=12,parentOffsetY=0/0,targetOffsetX=31,targetOffsetY=-26,hidden=true})
N.Apply()
local saved=N.Get('TargetFrame').comboPoints
assert(not N.Get('ComboFrame')and saved.anchor=='legacy'and saved.x==31 and saved.y==-26 and saved.hidden)
assert(combo:GetPoint(1)=='CENTER'and effectiveAlpha(combo)==0 and combo:IsShown())
for _,scale in ipairs({.75,1,1.25})do
 local layout=N.Get('TargetFrame');layout.scale=scale;layout.x=-140+280*(scale-.75)/.5
 N.Apply()
 local x,y=centerDistance(combo,target)
 closeEnough(x,31);closeEnough(y,-26);closeEnough(combo:GetEffectiveScale(),scale*.8)
end

start();local comboMover=selectMover('TargetFrame')
for _,h in pairs(S.handles)do assert(h.nativeName~='ComboFrame')end
local controls=assert(options.combo)
local sample=assert(comboMover.target.comboSample)
assert(controls:IsVisible()and controls.anchor:GetText()=='Saved position'and controls.hidden:GetChecked())
assert(sample.host:IsShown()and #sample.points==5 and sample.frame:GetAlpha()==.35)
for _,side in ipairs({'above','below','left','right'})do
 choose(controls.anchor,side)
 local axis=({above='TOP',below='BOTTOM',left='LEFT',right='RIGHT'})[side]
 assert(select(3,combo:GetPoint(1))==axis and select(3,sample.frame:GetPoint(1))==axis)
 assert(anchor(points[5])==combo and anchor(sample.points[5])==sample.frame)
 for i,point in ipairs(points)do
  local x,y=centerDistance(point,target)
  local sx,sy=centerDistance(sample.points[i],sample.host)
  closeEnough(x,sx);closeEnough(y,sy)
 end
end
controls.x:SetText('500');controls.x:Fire('OnEnterPressed')
controls.y:SetText('-17.5');controls.y:Fire('OnEnterPressed')
assert(S.MoverComboPoints().x==N.ComboOffsetLimit and S.MoverComboPoints().y==-17.5)
controls.hidden:SetChecked(false);controls.hidden:Fire('OnClick')
assert(sample.frame:GetAlpha()==1 and effectiveAlpha(combo)==0 and N.Get('TargetFrame').comboPoints==saved)
selectMover('PlayerFrame');assert(not sample.host:IsShown()and not controls:IsVisible())
closeEnough(effectiveAlpha(combo),.65*.6)
assert(S.SetArrangementFilter('storm'));assert(S.SetArrangementFilter('native'));selectMover('TargetFrame')
assert(sample.host:IsShown()and controls.anchor:GetText()=='Right'and controls.y:GetText()=='-17.5')
assert(S.Cancel(false)and N.Get('TargetFrame').comboPoints==saved and not sample.host:IsShown())
assert(effectiveAlpha(combo)==0 and combo:GetPoint(1)=='CENTER'and anchor(points[5])==points[4])

start();selectMover('TargetFrame');choose(controls.anchor,'below')
controls.x:SetText('12');controls.x:Fire('OnEnterPressed')
controls.hidden:SetChecked(false);controls.hidden:Fire('OnClick')
assert(S.Finish()and N.Get('TargetFrame').comboPoints.anchor=='below'and N.Get('TargetFrame').comboPoints.x==12)
assert(select(3,combo:GetPoint(1))=='BOTTOM');closeEnough(effectiveAlpha(combo),.65*.6)
start();selectMover('TargetFrame');controls.reset:Fire('OnClick')
assert(controls.anchor:GetText()=='Portrait arc'and controls.x:GetText()=='0'and not controls.hidden:GetChecked())
assert(combo:GetPoint(1)=='TOPRIGHT'and anchor(points[5])==points[4])
assert(S.Cancel(false)and select(3,combo:GetPoint(1))=='BOTTOM')
start();selectMover('TargetFrame');controls.reset:Fire('OnClick')
assert(S.Finish()and N.Get('TargetFrame').comboPoints==nil and N.Get('TargetFrame').alpha==.65)
assert(not N.Get('ComboFrame')and combo:GetPoint(1)=='TOPRIGHT')

-- Native updates still own visibility, highlights and fade alpha.
for _,state in ipairs({{'ROGUE',false,true,0},{'ROGUE',false,true,1},{'DRUID',true,true,5},
 {'DRUID',false,true,5},{'DRUID',true,false,5}})do
 local class,cat,hasTarget,pointsCount=unpack(state)
 local available=class=='ROGUE'or cat
 local visible=available and hasTarget and pointsCount>0
 if hasTarget then target:Show()else target:Hide()end
 if visible then combo:Show()else combo:Hide()end
 for i,point in ipairs(points)do point:SetAlpha(visible and i<=pointsCount and 1 or 0)end
 combo:SetAlpha(.4)
 event('PLAYER_TARGET_CHANGED');N.Apply()
 assert(combo:IsShown()==visible and combo:IsVisible()==visible and combo:GetAlpha()==.4)
 for i,point in ipairs(points)do assert(point:GetAlpha()==(visible and i<=pointsCount and 1 or 0))end
end
target:Show();combo:Show();target:Hide();assert(combo:IsShown()and not combo:IsVisible());target:Show()
T.combat=true;event('PLAYER_REGEN_DISABLED')
N.Get('TargetFrame').comboPoints={anchor='above',x=4,y=7};N.Apply()
N.Get('TargetFrame').comboPoints={anchor='right',x=9,y=-1,hidden=true};N.Apply()
assert(combo:GetPoint(1)=='TOPRIGHT');closeEnough(effectiveAlpha(combo),.65*.4)
T.combat=false;event('PLAYER_REGEN_ENABLED')
assert(select(3,combo:GetPoint(1))=='RIGHT'and effectiveAlpha(combo)==0)

start();selectMover('TargetFrame');controls.reset:Fire('OnClick')
T.combat=true;event('PLAYER_REGEN_DISABLED');S.driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
assert(not S.active and not sample.host:IsShown())
T.combat=false;event('PLAYER_REGEN_ENABLED');S.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
assert(N.Get('TargetFrame').comboPoints.hidden and select(3,combo:GetPoint(1))=='RIGHT'and effectiveAlpha(combo)==0)
assert(#T.messages==0,table.concat(T.messages,'\n'))
print('PASS: Arrange alignment, attachments, visibility, cycle prevention, target combo layout, migration, sample, Reset, Cancel and protected combat transitions')
