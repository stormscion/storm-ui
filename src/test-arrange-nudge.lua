local T=dofile('test-storm-gear-rack-fixture.lua')
local E=T.E
dofile('test-arrange-controls-fixture.lua')
local F=getmetatable(UIParent).__index
function F:EnableMouse(enabled)self.mouse=enabled end
function F:IsMouseEnabled()return self.mouse end
function F:EnableMouseWheel(enabled)self.wheel=enabled end
function F:IsMouseWheelEnabled()return self.wheel end
function F:SetNormalFontObject()end
function F:SetHighlightFontObject()end
function F:SetHeight(height)
 if self.height==height then return end
 self.height=height
 self:Fire('OnSizeChanged',self:GetWidth(),height)
end
E.ConfigWidgets.tip=function(frame,text)frame.tip=text end
E.GetConfigScale=function()return 1 end
E.OpenConfig=function()end
E.ModuleEnabled=function()return false end

local saved,preview,profile={},{},{}
E.Settings=function(module)return profile[module]end
local commits,cancels=0,0
E.Profiles={
 BeginSetup=function()return true end,Info=function()end,SetupRequired=function()return false end,
 SetupValues=function()return profile end,
 CommitSetup=function()commits=commits+1;return true end,
 CancelSetup=function()cancels=cancels+1 end,
}
E.NativeLayout={
 LegacyOwns=function()return false end,Get=function(name)return saved[name]end,
 Apply=function()end,SetPreview=function(name,value)preview[name]=value end,
 ClearPreviews=function()preview={}end,Set=function(name,value)saved[name]=value end,
}
UIParent:SetScale(.8)
PlayerFrame=CreateFrame('Frame','PlayerFrame',UIParent)
TargetFrame=CreateFrame('Frame','TargetFrame',UIParent)
E.FrameRectInUI=function(frame)
 if not frame then return end
 local x=preview[frame:GetName()]and preview[frame:GetName()].x or 0
 local y=preview[frame:GetName()]and preview[frame:GetName()].y or 0
 return 80+x,120+x,80+y,120+y
end
local cursorX,cursorY=0,0
function GetCursorPosition()return cursorX,cursorY end
local textFocus
function GetCurrentKeyBoardFocus()return textFocus end
local owner,secureState
local bindings={F1='OtherAddonButton'}
function SetOverrideBindingClick(frame,_,key,name)
 assert(frame==owner and not T.combat)
 bindings[key]=name
end
local function clearArrows()
 for key in pairs(bindings)do if key~='F1'then bindings[key]=nil end end
end
function ClearOverrideBindings(frame)
 assert(frame==owner and not T.combat)
 clearArrows()
end
function RegisterStateDriver(frame,state,condition)
 assert(frame.template=='SecureHandlerStateTemplate'and state=='combat'and condition=='[combat] locked; ready')
 owner=frame
 secureState=assert(loadstring('return function(self,newstate)'..frame.attributes['_onstate-combat']..' end'))()
end
local function press(key)
 local name=bindings[key];if not name then return end
 T.shift=key:match('^SHIFT%-')~=nil
 _G[name]:Fire('OnClick','LeftButton')
 T.shift=nil
end

dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-setup.lua')
dofile('epoch-mods-combat-movers.lua')
dofile('epoch-mods-setup-preview.lua')
dofile('epoch-mods-setup-ui.lua')
local S=E.Setup
local function findHandle(label)
 for _,handle in pairs(S.handles)do if handle.label:GetText()==label then return handle end end
end
local function open()
 assert(S.StartArrangement())
 assert(S.SetArrangementFilter('native'))
 return findHandle('Player frame'),findHandle('Target frame')
end
local player,target=open()
local focus
for _,frame in ipairs(T.frames)do
 if frame.parent==S.previewBack and frame:GetText()=='Focus'then focus=frame;break end
end
assert(focus and focus.tip:find('Shift'))
assert(focus.point[1]=='BOTTOMRIGHT'and S.previewBack:GetHeight()==57)
S.ShowPreviewBack();assert(S.previewBack:GetHeight()==57)
T.alt=true
player:Fire('OnMouseDown','LeftButton')
assert(S.focused and focus:GetText()=='Show all'and S.previewBack.focusName:GetText()=='Player frame')
assert(not S.previewBack.filters[1]:IsShown())
player:Fire('OnMouseDown','LeftButton');T.alt=false
assert(not S.focused and S.previewBack.filters[1]:IsShown())
local options,choose
function E.ResourceChoiceMenu(_,list,_,callback)options,choose=list,callback end
focus:Fire('OnClick')
S.previewBack.focusName:Fire('OnClick')
local found
for _,option in ipairs(options)do if option.value==target then found=option end end
assert(found and found.label=='Target frame')
choose(found.value)
assert(target:GetAlpha()==1 and player:GetAlpha()==0 and E.GetSelectedLayoutMover()==target)
StormUIEscapeWindow:Hide()
assert(S.active and not S.focused and player:GetAlpha()==1 and target:GetAlpha()==1)
target:Hide();target:Show()
focus:Fire('OnClick')
assert(player:GetAlpha()==1 and target:GetAlpha()==1)
focus:Fire('OnUpdate');assert(not bindings.UP)
player:Fire('OnMouseDown','LeftButton');player:Fire('OnMouseUp','LeftButton')
local menu=S.visibilityMenu
assert(menu:IsShown()and menu.owner==player)
assert(target:GetAlpha()==0 and target:IsShown()and TargetFrame:GetAlpha()==1)
focus:Fire('OnUpdate');assert(bindings.UP and bindings['SHIFT-LEFT']and not bindings.ESCAPE)
press('RIGHT');press('SHIFT-UP');press('LEFT');press('DOWN')
assert(math.abs(preview.PlayerFrame.x)<.001 and math.abs(preview.PlayerFrame.y-9)<.001)
assert(menu:IsShown()and not saved.PlayerFrame and S.previewMoved)

textFocus=menu.inputs.alpha.box
press('RIGHT');assert(math.abs(preview.PlayerFrame.x)<.001)
focus:Fire('OnUpdate');assert(not bindings.RIGHT)
textFocus=nil
focus:Fire('OnUpdate');assert(bindings.RIGHT)
player:Fire('OnDragStart');assert(target:GetAlpha()==0)
press('UP');assert(math.abs(preview.PlayerFrame.y-9)<.001)
focus:Fire('OnUpdate');assert(not bindings.UP)
cursorX,cursorY=8,-4
player:Fire('OnUpdate');player:Fire('OnDragStop');assert(target:GetAlpha()==0)
assert(math.abs(preview.PlayerFrame.x-10)<.001 and math.abs(preview.PlayerFrame.y-4)<.001)
focus:Fire('OnClick');assert(target:GetAlpha()==1 and focus:GetText()=='Focus')
player:Fire('OnDragStart');assert(target:GetAlpha()==0)
player:Fire('OnDragStop');assert(target:GetAlpha()==1)
focus:Fire('OnUpdate');press('SHIFT-RIGHT')
assert(S.Finish()and commits==1 and math.abs(saved.PlayerFrame.x-20)<.001 and math.abs(saved.PlayerFrame.y-4)<.001)
assert(not bindings.RIGHT and not focus:IsShown()and not player:IsShown()and S.previewBack:GetHeight()==57)

open();target:Fire('OnMouseDown','LeftButton');focus:Fire('OnUpdate');press('UP')
assert(preview.TargetFrame and S.Cancel(false)and cancels==1 and not saved.TargetFrame)
assert(not bindings.UP and not preview.TargetFrame)

open();player:Fire('OnMouseDown','LeftButton');focus:Fire('OnClick');focus:Fire('OnUpdate')
assert(bindings.UP and target:GetAlpha()==0)
T.combat=true
secureState({ClearBindings=clearArrows},'locked')
S.driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
assert(not S.active and not S.layoutEditing and not bindings.UP and bindings.F1=='OtherAddonButton')
assert(cancels==2 and target:GetAlpha()==1 and not focus:IsShown())
T.combat=false;S.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
assert(not S.focused)
assert(not bindings.RIGHT and saved.PlayerFrame and not saved.TargetFrame)

dofile('epoch-mods-progress-banners.lua')
local bannerLayout={x=4,y=-20,scale=125}
profile.questing={enabled=true,completionBannerLayout=bannerLayout}
assert(S.StartArrangement('questing'))
local banner=findHandle('Quest completion banner')
banner:Fire('OnMouseDown','LeftButton');focus:Fire('OnUpdate')
press('RIGHT');press('RIGHT');press('SHIFT-DOWN')
assert(bannerLayout.x==6 and bannerLayout.y==-30 and bannerLayout.scale==125)
assert(S.Finish()and commits==2 and not bindings.RIGHT)
print('PASS: Arrange arrows, Shift, text focus, drag, draft save and cancel, and combat cleanup')
