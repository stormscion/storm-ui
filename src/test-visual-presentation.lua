assert(_VERSION=='Lua 5.1')

local function noop()end
local function near(a,b)return math.abs(a-b)<.001 end
local W={}
local function widget(parent)
 return setmetatable({parent=parent,shown=true,scripts={},hooks={},events={},alpha=1,level=4}, {__index=W})
end
function W:Fire(event,...)
 if self.scripts[event]then self.scripts[event](self,...)end
 for _,hook in ipairs(self.hooks[event]or{})do hook(self,...)end
end
function W:SetScript(event,fn)self.scripts[event]=fn end
function W:GetScript(event)return self.scripts[event]end
function W:HookScript(event,fn)
 self.hooks[event]=self.hooks[event]or{}
 table.insert(self.hooks[event],fn)
end
function W:RegisterEvent(event)self.events[event]=true end
function W:UnregisterAllEvents()self.events={}end
function W:IsShown()return self.shown end
function W:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function W:Show()
 if self.shown then return end
 self.shown=true;self:Fire('OnShow')
end
function W:Hide()
 if not self.shown then return end
 self.shown=false;self:Fire('OnHide')
end
function W:GetFrameLevel()return self.level end
function W:SetFrameLevel(level)self.level=level end
function W:SetSize(w,h)self.width,self.height=w,h;self.layouts=(self.layouts or 0)+1 end
function W:SetHeight(h)self.height=h end
function W:GetWidth()return self.width end
function W:GetHeight()return self.height end
function W:GetParent()return self.parent end
function W:SetParent(parent)self.parent=parent end
function W:SetPoint(...)self.point={...}end
function W:SetScale(scale)assert(scale>0);self.scale=scale end
function W:SetAlpha(alpha)self.alpha=alpha end
function W:GetAlpha()return self.alpha end
function W:SetText(text)self.text=text end
function W:GetText()return self.text end
function W:SetValue(value)self.value=value end
function W:SetTexture(path)self.path=path end
function W:SetTexCoord(...)self.coords={...}end
function W:GetTexCoord()return unpack(self.coords)end
function W:SetJustifyH(value)self.justify=value end
function W:SetVertexColor(...)self.vertex={...}end
function W:SetTextColor(...)self.color={...}end
function W:SetBackdropBorderColor(...)self.border={...}end
function W:SetThumbTexture(path)self.thumb=widget(self);self.thumb.path=path end
function W:GetThumbTexture()return self.thumb end
function W:CreateTexture()return widget(self)end
W.CreateFontString=W.CreateTexture
function W:ClearFocus()self.focus=false;self:Fire('OnEditFocusLost')end
function W:HasFocus()return self.focus end
for _,name in ipairs({'SetAllPoints','SetBackdrop','SetBackdropColor','SetTextInsets','SetJustifyV',
 'SetOrientation','EnableMouse','ClearAllPoints','SetStatusBarTexture','SetStatusBarColor',
 'SetMinMaxValues','SetBlendMode','SetFrameStrata','SetClampedToScreen','SetMovable','RegisterForDrag',
 'SetScrollChild','SetWordWrap'})do W[name]=noop end

local combat,mouse,now=false,0,0
local units={player='Player',target='Wolf',targettarget='Friend'}
function CreateFrame(_,_,parent)return widget(parent)end
function InCombatLockdown()return combat end
function IsMouseButtonDown()return mouse end
function GetTime()return now end
function GetSpellInfo()return 'Spell',nil,'Icon' end
function UnitGUID(unit)return units[unit]end
function UnitName(unit)return units[unit]end
function UnitExists(unit)return units[unit]and 1 or 0 end
function UnitClass()return 'Mage','MAGE' end
function UnitPowerType()return 0 end
function SetPortraitTexture(texture,unit)texture.path=units[unit]end
UIParent=widget()
PlayerFrame,TargetFrame=widget(UIParent),widget(UIParent)

local player={unitFadeOpacity=35,playerFadeOutOfCombat=true,priestAbsorbPlayer=false,
 priestAbsorbTarget=false,priestAbsorbTargetTarget=false}
local resources={horizontalTimers={cast=true}}
local P={ApplySettings=noop,BarTexture=noop,CreateActionCorners=noop,PaintActionCorners=noop}
local E={PlayerFrame=P,Interface={},Resources={HorizontalTimers={Size=function()return 195,13 end,Borderless=noop}},
 CPA={schemas={interface={sections={}}},IsClientFlag=function(v)return v==true or v==1 end,
  Get=function(_,_,default)return default end,Font=noop,Color=function(_,fallback)return unpack(fallback)end,Number=tostring},
 Settings=function(module)return module=='playerframe'and player or module=='resources'and resources or{}end,
 ModuleEnabled=function(module)return module=='playerframe'end}
EpochModsStormscion=E
dofile('epoch-mods-fonts.lua')
dofile('epoch-mods-ui-controls.lua')
local U=E.UIControls
local edit=widget()
edit.focus=true
U.StyleEditBox(edit);U.StyleEditBox(edit)
assert(edit.justify=='LEFT'and edit.border[3]==1 and #edit.hooks.OnEditFocusGained==1)
local committed,restores
restores=0
U.BindNumber(edit,function(value)committed=value end,function()restores=restores+1;edit:SetText('10')end)
assert(edit.justify=='CENTER')
edit:SetText('1e500');edit:Fire('OnEnterPressed')
assert(edit.uiNumericError and not committed and edit.focus and edit.border[2]<.7)
E.SetHigherContrast(true);U.RefreshContrast()
assert(edit.color[2]==.69 and edit.border[2]==.69)
edit:Fire('OnTextChanged',0);assert(edit.uiNumericError)
edit:SetText('12.5');edit:Fire('OnTextChanged',1)
assert(not edit.uiNumericError and edit.border[2]==.90)
edit:Fire('OnEnterPressed');assert(committed==12.5 and not edit.focus)
edit:Fire('OnEscapePressed');assert(restores==1 and edit:GetText()=='10')

local slider=U.Slider(UIParent)
local began,results,hidden=0,{},false
slider:SetScript('OnHide',function()hidden=true end)
U.BindSliderRelease(slider,function()began=began+1 end,function(_,apply)results[#results+1]=apply end)
local thumb=slider:GetThumbTexture()
U.SliderThumb(slider,10,16);assert(slider:GetThumbTexture()==thumb and #slider.hooks.OnEnter==1)
slider:Fire('OnEnter');assert(thumb.vertex[3]==1)
mouse=1;slider:Fire('OnMouseDown','LeftButton');slider:Fire('OnLeave')
slider:Fire('OnUpdate');assert(began==1 and #results==0 and thumb.vertex[3]==1)
mouse=0;slider:Fire('OnUpdate');slider:Fire('OnMouseUp','LeftButton')
assert(results[1]==true and #results==1 and not slider:GetScript('OnUpdate'))
local ticks=0
local function update()ticks=ticks+1 end
slider:SetScript('OnUpdate',update)
mouse=1;slider:Fire('OnMouseDown','LeftButton');slider:Fire('OnUpdate',.1)
assert(ticks==1,'drag handling preserves the control update script')
slider:Hide()
assert(hidden and results[2]==false and thumb.vertex[3]==.67 and slider:GetScript('OnUpdate')==update)
local scrollbar=widget();U.Scrollbar(scrollbar,14,12)
assert(scrollbar.thumb.width==10 and scrollbar.thumb.height==8)

local create=CreateFrame
local driver
function CreateFrame(kind,name,parent,template)
 local frame=create(kind,name,parent,template)
 if not parent then driver=frame end
 return frame
end
dofile('epoch-mods-frame-presentation.lua')
dofile('epoch-mods-unitframe-preview.lua')
P.ApplySettings()
driver:Fire('OnUpdate',.045)
assert(near(PlayerFrame.alpha,1+(.35-1)*.15625),'fade eases away from the initial opacity')
local previous=PlayerFrame.alpha
combat=true;driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
assert(near(PlayerFrame.alpha,previous),'interrupting a fade retains the current opacity')
driver:Fire('OnUpdate',.09);assert(PlayerFrame.alpha>previous and PlayerFrame.alpha<1)
E.SetReducedMotion(true);assert(PlayerFrame.alpha==1 and not driver:GetScript('OnUpdate'))
combat=false;driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');assert(PlayerFrame.alpha==.35 and not driver:GetScript('OnUpdate'))

assert(P.Preview(true))
local V=P.PreviewUI
assert(not V.root:GetScript('OnUpdate')and V.cast.label.text=='0.9')
assert(V.samples.player.point[4]==V.root.width-(V.samples.target.point[4]+V.samples.target.width))
local mini=V.samples.targettarget
assert(mini.width==93 and mini.portrait.width==35 and mini.art.coords[2]==.7265625)
assert(mini.name.justify=='LEFT'and mini.name.width==46 and mini.name.point[4]==68)
E.SetReducedMotion(false)
local layouts=V.samples.player.hp.layouts
now=1.25;V.root:Fire('OnUpdate',.1)
assert(V.samples.player.hp.layouts==layouts and V.cast.value==.5 and V.cast.spark.point[4]==97.5)
units.target='Bear';V.root:Fire('OnEvent','PLAYER_TARGET_CHANGED')
assert(V.samples.target.name.text=='Bear'and V.samples.target.portrait.path=='Bear')
local view=widget(UIParent);view:SetSize(400,180)
local section={id='portraits',title='Portraits'}
V.RenderEmbedded(view,section)
assert(view.unitFrameSample.target.name.text=='Bear')
units.target='Boar';view.unitFrameSample:Fire('OnEvent','PLAYER_TARGET_CHANGED')
assert(view.unitFrameSample.target.name.text=='Boar')
V.RenderEmbedded(view,{id='horizontal_timers',title='Horizontal timers'})
assert(not view.unitFrameSample.target:IsShown()and view.unitFrameSample.cast:IsShown())
view.unitFrameSample:Hide();assert(not next(view.unitFrameSample.events))
P.StopPreview();assert(not next(V.root.events)and not V.root:GetScript('OnUpdate'))
print('PASS: visual controls, interrupted fades, reduced motion and unit frame previews (Lua 5.1)')
