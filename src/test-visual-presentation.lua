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
local surfaceApplies={}
local I={ApplySettings=noop,RegisterSurfaceApply=function(module,apply)
 local handlers=surfaceApplies[module]or{}
 handlers[#handlers+1]=apply;surfaceApplies[module]=handlers
end}
function I.ApplySurface(module)
 for _,apply in ipairs(surfaceApplies[module]or{})do apply()end
end
local E={PlayerFrame=P,Interface=I,Resources={HorizontalTimers={Size=function()return 195,13 end,Borderless=noop}},
 CPA={schemas={interface={sections={}}},IsClientFlag=function(v)return v==true or v==1 end,
  Get=function(_,_,default)return default end,Font=noop,Color=function(_,fallback)return unpack(fallback)end,Number=tostring},
 Settings=function(module)return module=='playerframe'and player or module=='resources'and resources or{}end,
 ModuleEnabled=function(module)return module=='playerframe'end}
EpochModsStormscion=E
E.CPA.SetPanelAppearance=function(panel,role)panel.uiRole=role end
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
local fadeDriver=driver
driver:Fire('OnUpdate',.045)
assert(near(PlayerFrame.alpha,1+(.35-1)*.15625),'fade eases away from the initial opacity')
local previous=PlayerFrame.alpha
combat=true;driver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
assert(near(PlayerFrame.alpha,previous),'interrupting a fade retains the current opacity')
driver:Fire('OnUpdate',.09);assert(PlayerFrame.alpha>previous and PlayerFrame.alpha<1)
E.SetReducedMotion(true);assert(PlayerFrame.alpha==1 and not driver:GetScript('OnUpdate'))
combat=false;driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');assert(PlayerFrame.alpha==.35 and not driver:GetScript('OnUpdate'))
player.unitFadeOpacity=0;P.ApplySettings();assert(PlayerFrame.alpha==0)
player.unitFadeOpacity=35;P.ApplySettings();assert(PlayerFrame.alpha==.35)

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
-- Exercise the production cast renderer as well as the optional-module fallback.
function W:GetTexture()return self.path end
function W:GetValue()return self.value end
function W:SetWidth(w)self.width=w end
function W:SetGradientAlpha(...)self.gradient={...}end
function W:SetJustifyV(value)self.vertical=value end
E.CPA.Color=function(value)return unpack(value)end
dofile('cpa-horizontal-timers.lua')
local H=E.HorizontalBars
function W:GetEffectiveScale()return 1 end
E.ClientCompat={PixelToUIUnitFactor=function()return .5 end}
local cfg=H.LoadSettings()
function SetPortraitToTexture(region,path)region:SetTexture(path);region.circular=true end
local sample=H.NewCastPreview(view)
H.PaintCastPreview(sample,.5,true)
assert(sample.trim.icon:IsShown()and sample.name.text=='Healing Touch'and sample.time.text=='1.3')
local function checkCastAlignment()
 local top,bottom=sample.trim.divider,sample.trim.dividerLower
 assert(top:IsShown()==sample.stormStyle and bottom:IsShown()==sample.stormStyle)
 assert(top.gradient[9]==0 and bottom.gradient[5]==0 and top.gradient[5]==bottom.gradient[9])
 assert(top.height+bottom.height==sample.height-4 and top.width==.5 and bottom.width==.5)
 assert(top.gradient[1]=='VERTICAL'and top.gradient[5]<.3 and not sample.trim.cap)
 for _,i in ipairs({3,7})do
  local corner=sample.glass[i]
  assert(corner:IsShown()==sample.stormStyle)
  if sample.stormStyle then
   assert(corner.shape==sample.track[i].shape and corner.to==sample.width-sample.inset)
   assert(near(corner.coords[2],.98)and near(sample.rim[i].coords[2],.98))
  end
 end
 for _,label in ipairs({sample.name,sample.time})do
  assert(label.height==sample.height and label.vertical=='MIDDLE')
  assert(label.point[2]==sample and label.point[5]==.5)
 end
end
checkCastAlignment()
assert(sample.trim.icon.circular and sample.trim.edge:IsShown()and sample.spark:IsShown()and not sample.lag)
assert(sample.labelSize==8 and sample.g>sample.r and not sample.trim.trail)
assert(sample.spark.path:find('CastSpark.tga',1,true)and sample.trim.edge.path==sample.spark.path)
local peak=sample.spark:GetAlpha()
H.PaintCastPreview(sample,1/3)
assert(sample.spark:GetAlpha()<peak)
E.SetReducedMotion(true)
H.PaintCastPreview(sample,.5)
assert(near(sample.spark:GetAlpha(),.62))
E.SetReducedMotion(false)
assert(sample.trim.bezel.path:find('CastBezel.tga',1,true)and sample.trim.icon.point[2]==sample.trim.bezel)
for _,height in ipairs({12,13,18,27,38})do
 cfg.castHeight=height
 H.PaintCastPreview(sample,.5,true)
 assert(sample.trim.bezel.width==height and sample.trim.bezel.height==height)
 assert(near(sample.trim.icon.width,height*.9)and sample.trim.icon.height==sample.trim.icon.width)
 assert(sample.spark.width<sample.spark.height and sample.trim.edge.point[2]==sample.spark)
 assert(sample.spark.width<sample.spark.height*.45 and near(sample.spark.height,sample.trim.edge.height*1.12))
 assert(sample.name.height==height and sample.time.height==height)
 assert(sample.trim.edge.height==height-2*sample.inset and sample.trim.edge.point[5]==0)
 H.PaintCastPreview(sample,.995)
 assert(sample.trim.edge.height<height-2*sample.inset)
 assert(near(sample.spark.height,sample.trim.edge.height*1.12))
end
cfg.castHeight=nil
assert(H.CastOption('showCastIcon')and H.CastOption('showCastSpark')and not H.CastOption('showLagSpark'))
cfg.showCastSpark,cfg.showLagSpark=true,true
H.PaintCastPreview(sample,.5,true)
assert(sample.lag:IsShown()and sample.lagAt>sample.sparkAt)
assert(sample.trim.edge:IsShown()and sample.trim.edge.width==1.25)
H.PaintCastPreview(sample,0)
assert(not sample.spark:IsShown()and not sample.trim.edge:IsShown())
cfg.showCastSpark,cfg.showCastIcon=false,false
H.PaintCastPreview(sample,.6,true)
assert(sample.lag:IsShown()and not sample.trim.icon:IsShown()and not sample.trim.bezel:IsShown()and sample.iconSpace==0)
assert(not sample.spark:IsShown()and not sample.trim.edge:IsShown())
cfg.showCastIcon,cfg.showLagSpark=true,false
local style=E.CPA.schemas.horizontalBars.sections[1].fields[2]
assert(style.key=='horizontalTimers.castStyle'and style.default==2)
cfg.castStyle,cfg.showSpellRank=2,true
H.PaintCastPreview(sample,.8,true)
assert(sample.trim.icon:IsShown()and sample.trim.icon.path and sample.name.text=='Healing Touch 7')
assert(not sample.lag:IsShown())
cfg.castWidth,cfg.castHeight=70,8
H.PaintCastPreview(sample,.95,true)
assert(not sample.trim.icon:IsShown()and sample.iconSpace==0)
checkCastAlignment()
cfg.castStyle,cfg.showSpellRank=1,false
H.LoadSettings()
H.PaintCastPreview(sample,.2,true)
assert(not sample.trim.divider:IsShown()and sample.name.text=='Healing Touch'and sample.time.text=='2')
assert(sample.spark.path:find('UI-CastingBar-Spark',1,true)and sample.spark:GetAlpha()==1)
checkCastAlignment()
assert(not sample.trim.edge:IsShown())
cfg.castStyle=nil
H.PaintCastPreview(sample,.2,true)
assert(sample.trim.divider:IsShown()and not sample.trim.icon:IsShown())
local demo=widget(UIParent);demo:SetSize(400,180)
V.RenderEmbedded(demo,{id='horizontal_timers',title='Cast bars'})
local animated=demo.unitFrameSample.cast
animated:Fire('OnUpdate',.1)
assert(animated.value==.5)
E.SetReducedMotion(true)
V.RefreshMotion()
assert(not animated:GetScript('OnUpdate'))
E.HealPredictionBackend={DirectHealFamilies={2054}}
function GetSpellInfo(id)if id==2054 then return 'Heal' end end
local current
E.Resources.ReadActiveCast=function()if current then return unpack(current)end end
function GetNetStats()return 0,0,80,150 end
function GetNumSpellTabs()return 1 end
function GetSpellTabInfo()return nil,nil,0,1 end
function GetSpellName()return 'Heal','Rank 10'end
cfg.castWidth,cfg.castHeight,cfg.showLagSpark=195,15,true
H.Apply()
local live=H.bars.cast
local function spell(event,id)
 H.driver:Fire('OnEvent','UNIT_SPELLCAST_'..event,'player','Heal','Rank 4',id)
end
current={'Heal',10,12,false,'4','heal'}
now=11;spell('START',1);H.driver:Fire('OnUpdate')
assert(live.name.text=='Heal 4'and live.lagAt>live.width*.9)
assert(live.g>live.r and live.g>live.b)
assert(near(live.fill.right,(live.iconSpace+live.width-live.inset)/2))
now=11.91;current=nil;spell('STOP',1);spell('SUCCEEDED',1);H.driver:Fire('OnUpdate')
assert(live:IsShown()and live.fill.right==live.width-live.inset and not live.lag:IsShown())
now=12.03;H.driver:Fire('OnUpdate');assert(not live:IsShown())
current={'Heal',13,15,false,'10','heal'}
now=14;spell('START',2);H.driver:Fire('OnUpdate');assert(live.name.text=='Heal')
current=nil;spell('INTERRUPTED',2);H.driver:Fire('OnUpdate');assert(not live:IsShown())
current={'Heal',15,17,true,'4','heal'}
now=15;spell('CHANNEL_START',3);H.driver:Fire('OnUpdate')
assert(live.fill.right==live.width-live.inset and live.lagAt<live.width*.25)
now=16;spell('SUCCEEDED',3);H.driver:Fire('OnUpdate');assert(live.value==.5)
assert(live.g>live.b)
current={'Blizzard',17,20,true,'1','ice'}
now=18;spell('CHANNEL_START',4);H.driver:Fire('OnUpdate')
assert(live.b>live.g and live.b>live.r)
current={'Wrath',18,20,false,'1','nature'}
spell('START',5);H.driver:Fire('OnUpdate')
assert(live.r>live.g and live.g>live.b)
cfg.contextCastColors=false
resources.lanes={castColor={.4,.1,.9,1}}
H.LoadSettings();H.Apply();H.driver:Fire('OnUpdate')
assert(live.r==.4 and live.g==.1 and live.b==.9)

local actionSettings={actionLayout={enabled=false,selected=1}}
local barsOn=true
local settings,moduleEnabled,get=E.Settings,E.ModuleEnabled,E.CPA.Get
E.Settings=function(module)if module=='interface'then return actionSettings end;return settings(module)end
E.ModuleEnabled=function(module)if module=='actionBars'then return barsOn end;return moduleEnabled(module)end
E.CPA.Get=function(module,path,fallback)
 if module~='interface'then return get(module,path,fallback)end
 local value=actionSettings
 for key in path:gmatch('[^.]+')do
  if type(value)~='table'then return fallback end
  value=value[key]
 end
 if value==nil then return fallback end
 return value
end
I.ActionPages={}
dofile('epoch-mods-action-layout.lua')
E.CPA.modules=E.CPA.modules or{}
dofile('epoch-mods-interface-sections.lua')
local fades=P.Presentation
local opacity=fades.ActionBarOutsideCombatOpacity
local sliderField,hoverField,count=nil,nil,0
for _,field in ipairs(I.ActionBarEditorFields)do
 if field.key=='actionBarOutsideCombatOpacity.main'then sliderField=field end
 if field.key=='actionBarFadeHover.main'then hoverField=field end
 if field.label=='Outside combat opacity (%)'then count=count+1 end
 assert(field.label~='Show only in combat' and field.label~='Fade outside combat' and field.label~='Fade opacity (%)')
end
assert(count==19 and I.SettingsOwner(sliderField.key)=='actionBars')
assert(sliderField.type=='range' and sliderField.min==0 and sliderField.max==100 and sliderField.visible)
actionSettings.actionLayout.enabled=true
assert(sliderField.visible() and sliderField.getDefault()==100 and not hoverField.visible())
actionSettings.actionBarsFadeOutOfCombat=1
actionSettings.actionBarsFadeOpacity=42
assert(sliderField.getDefault()==42 and hoverField.visible())
assert(opacity('pet')==42 and opacity('page2')==100 and actionSettings.actionBarFade==nil)
actionSettings.actionBarFade={main=true,pet=false,right=true,page2=true}
actionSettings.actionBarFadeOpacity={right=4,page2=63}
assert(opacity('main')==42 and opacity('right')==10 and opacity('pet')==100 and opacity('page2')==63)
actionSettings.actionBarCombatOnly={main=true}
actionSettings.actionBarFadeHover={main=true,page2=false}
assert(sliderField.visible() and sliderField.getDefault()==0 and not hoverField.visible())

actionSettings.actionLayout.enabled=false
local focused,editing,hasVehicle
function GetMouseFocus()return focused end
function UnitHasVehicleUI()return hasVehicle end
I.IsActionBarEditing=function(id)return editing and id=='main'end
ActionButton1,BonusActionButton1,MultiBarRightButton1=widget(UIParent),widget(UIParent),widget(UIParent)
StormUIActionPage2Button1,StormUIProwlButton1=widget(UIParent),widget(UIParent)
fades.TrackActionWidget(StormUIProwlButton1,'main')
fades.SetLayoutAlpha(ActionButton1,'main',.8)
E.SetReducedMotion(true)
I.ApplySurface('actionBars')
assert(ActionButton1.alpha==0 and BonusActionButton1.alpha==0 and StormUIProwlButton1.alpha==0)
assert(near(MultiBarRightButton1.alpha,.1) and near(StormUIActionPage2Button1.alpha,.63))
focused=ActionButton1;ActionButton1:Fire('OnEnter');fadeDriver:Fire('OnUpdate',.18)
assert(ActionButton1.alpha==0 and not fadeDriver:GetScript('OnUpdate'))
editing=true;fades.Refresh(false);assert(ActionButton1.alpha==.8)
editing=false;fades.Refresh(false);assert(ActionButton1.alpha==0)
StormUIQuickBinding=widget(UIParent);StormUIQuickBinding:Show();fades.Refresh(true)
assert(ActionButton1.alpha==.8 and MultiBarRightButton1.alpha==1)
StormUIQuickBinding=nil;fades.Refresh(true);assert(ActionButton1.alpha==0)
combat=true;fadeDriver:Fire('OnEvent','PLAYER_REGEN_DISABLED')
assert(ActionButton1.alpha==.8 and StormUIProwlButton1.alpha==1 and MultiBarRightButton1.alpha==1)
combat=false;fadeDriver:Fire('OnEvent','PLAYER_REGEN_ENABLED')
assert(ActionButton1.alpha==0 and near(MultiBarRightButton1.alpha,.1))
player.unitFadeOpacity=0;P.ApplySettings();assert(PlayerFrame.alpha==0)
hasVehicle=true;fadeDriver:Fire('OnEvent','UNIT_ENTERED_VEHICLE','player')
assert(PlayerFrame.alpha==1,'vehicle mode always restores the player frame')
assert(ActionButton1.alpha==0 and MultiBarRightButton1.alpha==1)
hasVehicle=false;fadeDriver:Fire('OnEvent','UNIT_EXITED_VEHICLE','player')
assert(PlayerFrame.alpha==0);player.unitFadeOpacity=35;P.ApplySettings()
assert(near(MultiBarRightButton1.alpha,.1))

actionSettings.actionBarOutsideCombatOpacity={main=1,right=100,page2=0}
focused=nil;I.ApplySurface('actionBars')
assert(near(ActionButton1.alpha,.008) and MultiBarRightButton1.alpha==1 and StormUIActionPage2Button1.alpha==0)
focused=ActionButton1;ActionButton1:Fire('OnEnter');fadeDriver:Fire('OnUpdate',.18)
assert(ActionButton1.alpha==.8 and BonusActionButton1.alpha==1)
focused=nil;ActionButton1:Fire('OnLeave');fadeDriver:Fire('OnUpdate',.18)
assert(near(ActionButton1.alpha,.008))
E.SetReducedMotion(false)
actionSettings.actionBarOutsideCombatOpacity.main=0;I.ApplySurface('actionBars')
fadeDriver:Fire('OnUpdate',.15);fadeDriver:Fire('OnUpdate',.04)
assert(ActionButton1.alpha==0 and BonusActionButton1.alpha==0 and StormUIProwlButton1.alpha==0)
barsOn=false;I.ApplySurface('actionBars')
assert(ActionButton1.alpha==.8 and StormUIActionPage2Button1.alpha==1)
barsOn=true

E.ResourceConfigUI={Get=E.CPA.Get,Text=function(parent)return widget(parent)end,Font=noop}
dofile('epoch-mods-config-focus-samples.lua')
local actionSample=E.CreateConfigSample(UIParent,380,120)
actionSample.setupPreview=true
function GetActionTexture()return 'SampleAction' end
function GetBindingKey()return '1' end
E.RenderConfigSample(actionSample,'actionBars')
assert(actionSample.textureCount==0 and actionSample.labels[2].text=='Visible in combat')
actionSettings.actionBarOutsideCombatOpacity.main=28
E.RenderConfigSample(actionSample,'actionBars')
assert(near(actionSample.textures[3].vertex[4],.28) and actionSample.textures[3].path:find('SampleAction',1,true))
assert(actionSample.labels[2].text=='1')
actionSample.savedSampleProfile={interface={actionBarFade={main=true},actionBarsFadeOpacity=65}}
E.RenderConfigSample(actionSample,'actionBars',{id='action_bars'})
assert(near(actionSample.textures[3].vertex[4],.65) and opacity('main')==28)
print('PASS: visual controls, unit frame previews and action bar opacity (Lua 5.1)')
