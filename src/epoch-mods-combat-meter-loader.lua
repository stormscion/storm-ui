-- Keep settings, styling and group eligibility in the host. The collector is a separate addon.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local id,addon='combatMeter','StormUICombatMeter'
local L={header=30,padding=8,defaultScale=60,minScale=40,maxScale=160,historyLimit=8}
E.CombatMeterLoader=L
L.icons={
 damage=[[Interface\Icons\INV_Sword_04]],healing=[[Interface\Icons\Spell_Holy_Heal]],
 pull=[[Interface\Icons\INV_Misc_PocketWatch_01]],session=[[Interface\Icons\INV_Misc_Book_09]],
 history=[[Interface\Icons\INV_Misc_Note_01]],total=[[Interface\Icons\INV_Misc_Book_09]],
 settings=[[Interface\Icons\INV_Misc_Gear_01]],
 collapse=[[Interface\Buttons\UI-MinusButton-Up]],expand=[[Interface\Buttons\UI-PlusButton-Up]],
}

function L.GroupSize()
 return GetNumRaidMembers and GetNumRaidMembers() or 0,GetNumPartyMembers and GetNumPartyMembers() or 0
end

function L.Available()
 if not GetAddOnInfo then return LoadAddOn~=nil end
 local name,_,_,enabled,loadable,reason=GetAddOnInfo(addon)
 return name and (loadable or enabled and reason=='DEMAND_LOADED')
end

local function clamp(value,low,high,fallback)
 return math.max(low,math.min(high,tonumber(value)or fallback))
end
L.Clamp=clamp
function L.RowGap(cfg)return clamp(cfg.rowGap,0,12,2)end
function L.Geometry(cfg,expanded)
 local width=clamp(cfg.width,210,560,278)
 local rowHeight=clamp(cfg.rowHeight,15,34,20)
 local rows=math.floor(clamp(cfg.rows,3,16,8))
 local fullHeight=L.header+L.padding+rows*rowHeight+(rows-1)*L.RowGap(cfg)
 local height=cfg.collapsed and not expanded and L.header or fullHeight
 return width,rowHeight,rows,height,clamp(cfg.scale,L.minScale,L.maxScale,L.defaultScale)/100,fullHeight
end
function L.Anchor(frame,cfg,expanded)
 local _,_,_,_,scale,fullHeight=L.Geometry(cfg,expanded)
 frame:SetScale(scale)
 frame:ClearAllPoints()
 frame:SetPoint('TOP',UIParent,'CENTER',(cfg.x or 0)/scale,(cfg.y or 0)/scale+fullHeight/2)
end
function L.BackgroundAlpha(cfg)
 if cfg.showBackground==false then return 0 end
 return clamp(cfg.background,0,100,80)/100
end

-- Use the meter's outer edge, and the selected row's top when aligning a tooltip.
function L.PlaceBeside(popup,owner,align,gap)
 local rect=E.FrameRectInUI
 local left,right,bottom,top
 local screenLeft,screenRight,screenBottom,screenTop
 if rect then
  left,right,bottom,top=rect(owner)
  screenLeft,screenRight,screenBottom,screenTop=rect(UIParent)
 end
 popup:ClearAllPoints()
 if not(left and right and top and bottom and screenLeft and screenRight and screenTop and screenBottom)then
  popup:SetPoint('TOPLEFT',owner,'TOPRIGHT',gap,0)
  return
 end
 local scale=popup:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local width,height=popup:GetWidth()*scale,popup:GetHeight()*scale
 local rowTop=top
 if align then
  local _,_,_,alignedTop=rect(align)
  rowTop=alignedTop or top
 end
 local x,y
 if screenRight-right>=width+gap then
  x=right+gap
 elseif left-screenLeft>=width+gap then
  x=left-gap-width
 else
  x=clamp(right-width,screenLeft,screenRight-width,screenLeft)
  if screenTop-top>=height+gap or screenTop-top>=bottom-screenBottom then y=top+gap+height
  else y=bottom-gap end
 end
 y=y or clamp(rowTop,screenBottom+height,screenTop,top)
 popup:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',(x-screenLeft)/scale,(y-screenBottom)/scale)
end

local fonts={'Use Storm UI font'}
for _,font in ipairs(E.fontChoices or {})do fonts[#fonts+1]=font.label end
local outlines={'','OUTLINE','THICKOUTLINE'}
function L.Font(label,cfg,size)
 local choice=E.fontChoices and E.fontChoices[(tonumber(cfg.font)or 1)-1]
 C.ApplyFont(label,choice and choice.path or E.GetUIFontPath(),size or cfg.textSize or 10,outlines[cfg.outline]or 'OUTLINE')
end
local textures={'Use Unit Frames',unpack(C.BarTextureNames)}
function L.Texture(choice,unitChoice)
 choice=tonumber(choice)
 if choice and choice>1 then return C.ResolveBarTexture(choice-1)end
 return C.ResolveBarTexture(unitChoice or C.Get('playerframe','unitBarTexture',1))
end
function L.Color(cfg,class)
 local color=cfg.classColors~=false and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
 if color then return color.r*.74+.05,color.g*.74+.05,color.b*.74+.05 end
 color=cfg.barColor
 if type(color)=='table' then return color.r or color[1]or .28,color.g or color[2]or .46,color.b or color[3]or .60 end
 return .28,.46,.60
end
local CLASS_ICONS=[[Interface\Glues\CharacterCreate\UI-CharacterCreate-Classes]]
local ROLE_ICONS=[[Interface\LFGFrame\UI-LFG-ICON-PORTRAITROLES]]
local roleCoords={TANK={0,19/64,22/64,41/64},HEALER={20/64,39/64,1/64,20/64},DAMAGER={20/64,39/64,22/64,41/64}}
local specCoords={.08,.92,.08,.92}
function L.Icon(mode,class,role,specIcon)
 if mode==2 and CLASS_ICON_TCOORDS then return CLASS_ICON_TCOORDS[class],CLASS_ICONS end
 if mode==3 then return roleCoords[role],ROLE_ICONS end
 if mode==4 and specIcon then return specCoords,specIcon end
end
function L.FullNumber(value)
 local text=tostring(math.floor(value+.5))
 local first,rest=text:match('^(%d+)(%d%d%d)$')
 if not first then return text end
 return first:reverse():gsub('(%d%d%d)','%1,'):reverse():gsub('^,','')..','..rest
end
function L.Readout(cfg,amount,seconds,total)
 local format=cfg.numberFormat==2 and L.FullNumber or C.Number
 local rate=format(amount/math.max(1,seconds))
 local mode=cfg.readout or 1
 local value=mode==2 and format(amount)or mode==3 and rate or format(amount)..' / '..rate
 if cfg.showShare then value=value..string.format('  %d%%',math.floor(total>0 and amount/total*100+.5 or 0))end
 return value
end

local events={'PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE','PLAYER_ENTERING_WORLD','ZONE_CHANGED_NEW_AREA','PLAYER_LOGOUT'}
local watcher=CreateFrame('Frame')
local ready,defaults
local function report(message)
 if L.warning~=message then L.warning=message;E.Print(message)end
 return false,message
end
function L.ApplySettings(event)
 if E.Profiles and E.Profiles.draft then return true end
 if not ready then return true end
 local cfg=L.SeedSettings(E.Settings(id))
 local enabled=cfg.enabled==true
 for _,event in ipairs(events)do
  if enabled then watcher:RegisterEvent(event)else watcher:UnregisterEvent(event)end
 end
 local raid,party=L.GroupSize()
 local eligible=enabled and (raid>0 or party>0 or cfg.trackSolo==true)
 if eligible and not E.CombatMeter then
  if InCombatLockdown() then watcher:RegisterEvent('PLAYER_REGEN_ENABLED');return true end
  watcher:UnregisterEvent('PLAYER_REGEN_ENABLED')
  if not L.Available()then return report('Install the Combat Meter package and restart WoW.')end
  local loaded,reason=LoadAddOn(addon)
  if not loaded or not E.CombatMeter then return report('Combat Meter could not load ('..tostring(reason or 'missing runtime')..').')end
 end
 watcher:UnregisterEvent('PLAYER_REGEN_ENABLED')
 L.warning=nil
 if E.CombatMeter then E.CombatMeter.ApplySettings(eligible,cfg,event)end
 return true
end

local function field(key,label,kind,default,options,min,max,step,tooltip)
 return {key=key,label=label,type=kind,default=default,options=options,min=min,max=max,step=step,tooltip=tooltip,
  stableDrag=kind=='range'}
end
local schema={
 title='Combat Meter',focusSections=true,hidePreview=true,
 description='Damage and effective healing for your group. The meter loads when you join a party or raid.',
 actions={{label='Arrange frames',method='Unlock'}},
 sections={
  {id='meter_sessions',title='Sessions',fields={
   field('autoSession','Start a new session in a new instance','toggle',true,nil,nil,nil,nil,
    'Keep up to eight recent sessions. Returning to the same run preserves its totals.'),
   field('trackSolo','Track solo combat','toggle',false),
  }},
  {id='meter_display',title='Bars and readout',fields={
   field('classColors','Use class colors','toggle',true),
   {key='barColor',label='Bar color',type='color',rgbOnly=true,default={.28,.46,.60},visibleWhen={key='classColors',equals=false}},
   field('barTexture','Bar texture','select',1,textures),
   field('barBorders','Show bar borders','toggle',true),
   {key='barBorderColor',label='Bar border color',type='color',rgbOnly=true,default={.40,.46,.52},
    visibleWhen={key='barBorders',notEquals=false}},
   {key='barBorderSize',label='Border thickness (px)',type='range',default=1,min=0,max=4,step=1,stableDrag=true,
    tooltip='Set to 0 to hide the bar border.',visibleWhen={key='barBorders',notEquals=false}},
   field('iconMode','Icon next to name','select',1,{'None','Class','Role','Specialization'}),
   field('numberFormat','Number format','select',1,{'Compact','Full'}),
   field('readout','Bar readout','select',1,{'Total and rate','Total only','DPS / HPS only'}),
   field('showShare','Show share of group total','toggle',false),
   field('pinSelf','Pin my row','toggle',false),
   field('font','Text font','select',1,fonts),
   field('textSize','Text size','range',10,nil,8,20,1),
   field('outline','Text outline','select',2,{'Normal','Thin','Thick'}),
  }},
  {id='meter_layout',title='Layout and opacity',fields={
   field('scale','Full scale (%)','range',L.defaultScale,nil,L.minScale,L.maxScale,1),
   field('width','Panel width','range',278,nil,210,560,1),
   field('rowHeight','Bar height','range',20,nil,15,34,1),
   field('rowGap','Bar spacing (px)','range',2,nil,0,12,1),
   field('rows','Visible rows','range',8,nil,3,16,1),
   field('headerOnHover','Show header on hover only','toggle',false,nil,nil,nil,nil,
    'Keep the bars at the top of the meter until you hover to reveal its controls.'),
   field('showBackground','Show panel background','toggle',true),
   field('background','Background opacity','range',80,nil,0,100,1),
   field('idleOpacity','Out of combat opacity','range',30,nil,0,100,1),
   field('combatOpacity','In combat opacity','range',100,nil,0,100,1),
  }},
 },
}
defaults={enabled=false,x=320,y=-155,hidden=false,collapsed=false}
local fields,visualSettings={},{}
for _,section in ipairs(schema.sections)do
 for _,option in ipairs(section.fields)do
  defaults[option.key]=option.default
  fields[option.key]=option
  visualSettings[option.key]=section.id~='meter_sessions'
  if option.key=='background'or option.key=='idleOpacity'or option.key=='combatOpacity'then option.stableDrag=true end
 end
end
function L.ApplyVisualSetting(key)
 if not visualSettings[key]then return false end
 local meter=E.CombatMeter
 if meter then
  if (key=='background'or key=='showBackground')and meter.view then L.PaintBackground(meter.view,meter.cfg)
  else meter.RefreshAppearance()end
 end
 return true
end
function L.SeedSettings(cfg)
 if not cfg.compactScaleV1 then
  -- The first build seeded 100% automatically. Keep explicitly resized layouts.
  if cfg.scale==100 and (cfg.width==nil or cfg.width==278)and(cfg.rowHeight==nil or cfg.rowHeight==20)
   and(cfg.rows==nil or cfg.rows==8)then cfg.scale=L.defaultScale end
  cfg.compactScaleV1=true
 end
 return C.MergeMissing(cfg,defaults)
end

local appearance
local function setAppearance(panel,key,value)
 if panel.sync or not panel.cfg or panel.cfg[key]==value then return end
 panel.cfg[key]=value
 if (key=='background'or key=='showBackground')and E.CombatMeter and panel.owner==E.CombatMeter.view then
  L.PaintBackground(panel.owner,panel.cfg)
 else panel.apply()end
end
local function addRange(panel,key,y)
 local W,field=E.ConfigWidgets,fields[key]
 local label=W.text(panel,field.label,12,-y-3,10,125)
 local slider=CreateFrame('Slider',nil,panel)
 slider:SetSize(85,17);slider:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-65,-y-2)
 slider:SetOrientation('HORIZONTAL');slider:EnableMouse(true)
 slider:SetMinMaxValues(field.min,field.max);slider:SetValueStep(1)
 local track=slider:CreateTexture(nil,'BACKGROUND')
 track:SetTexture([[Interface\Buttons\WHITE8X8]])
 track:SetPoint('LEFT',slider,'LEFT');track:SetPoint('RIGHT',slider,'RIGHT')
 track:SetHeight(4);track:SetVertexColor(.25,.35,.4,1)
 W.sliderThumb(slider,6,14)
 local box=W.editBox(panel,46,20);box:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-y)
 panel.edits[#panel.edits+1]=box
 local function refresh()
  local value=clamp(panel.cfg[key],field.min,field.max,field.default)
  panel.sync=true
  slider:SetValue(value);box:SetText(tostring(value))
  panel.sync=nil
  if key=='background'or key=='barBorderSize'then
   local enabled=key=='background'and panel.cfg.showBackground~=false or key=='barBorderSize'and panel.cfg.barBorders~=false
   slider:EnableMouse(enabled);box:EnableMouse(enabled)
   local alpha=enabled and 1 or .4
   slider:SetAlpha(alpha);box:SetAlpha(alpha);label:SetAlpha(alpha)
   if not enabled then box:ClearFocus()end
  end
 end
 slider:SetScript('OnValueChanged',function(_,value)
  if panel.sync or not panel.cfg then return end
  value=math.floor(value+.5)
  box:SetText(tostring(value))
  setAppearance(panel,key,value)
 end)
 box:SetScript('OnEnterPressed',function(self)
  if not panel.cfg then return end
  local value=tonumber(self:GetText())
  if value then setAppearance(panel,key,math.floor(clamp(value,field.min,field.max,field.default)+.5))end
  self:ClearFocus();refresh()
 end)
 box:SetScript('OnEscapePressed',function(self)self:ClearFocus();if panel.cfg then refresh()end end)
 panel.refreshers[key]=refresh
end
local function addChoice(panel,key,y)
 local W,field=E.ConfigWidgets,fields[key]
 W.text(panel,field.label,12,-y-4,10,125)
 local choices={}
 for index,label in ipairs(field.options)do choices[index]={value=index,label=label}end
 local drop=W.dropdown(panel,'',131,function(anchor)
  if not panel.cfg then return end
  panel.menu=E.ResourceChoiceMenu(anchor,choices,panel.cfg[key],function(value)
   if not panel.cfg then return end
   setAppearance(panel,key,value)
   panel.refreshers[key]()
  end)
 end)
 drop:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-y)
 panel.refreshers[key]=function()drop:SetText(field.options[panel.cfg[key]]or field.options[field.default])end
end
local function addToggle(panel,key,y)
 local W,field=E.ConfigWidgets,fields[key]
 local checkbox=W.checkButton(panel);checkbox:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-y-2)
 W.text(panel,field.label,36,-y-3,10,200)
 if checkbox.SetHitRectInsets then checkbox:SetHitRectInsets(-2,-190,-3,-3)end
 checkbox:SetScript('OnClick',function(self)
  setAppearance(panel,key,not not self:GetChecked())
  if panel.cfg and key=='showBackground'then panel.refreshers.background()end
  if panel.cfg and key=='classColors'and panel.refreshers.barColor then panel.refreshers.barColor()end
  if panel.cfg and key=='barBorders'then
   panel.refreshers.barBorderSize()
   if panel.refreshers.barBorderColor then panel.refreshers.barBorderColor()end
  end
 end)
 panel.refreshers[key]=function()checkbox:SetChecked(panel.cfg[key]~=false)end
end
local pickerLayout,pickerHooked
local function restoreColorPicker(picker)
 if not pickerLayout then return end
 local previous=pickerLayout;pickerLayout=nil
 picker.stormColorOwner=nil
 picker:ClearAllPoints()
 for _,point in ipairs(previous.points)do picker:SetPoint(unpack(point,1,5))end
 picker:SetFrameStrata(previous.strata)
end
local function placeColorPicker(panel)
 local picker=ColorPickerFrame
 if not (picker and picker.stormColorOwner==panel and picker:IsShown())then return end
 if not pickerLayout then
  local points={}
  for i=1,picker:GetNumPoints()do points[i]={picker:GetPoint(i)}end
  pickerLayout={points=points,strata=picker:GetFrameStrata()}
  if not pickerHooked then picker:HookScript('OnHide',restoreColorPicker);pickerHooked=true end
 end
 picker:SetFrameStrata('TOOLTIP')
 L.PlaceBeside(picker,panel,nil,8)
 if picker.Raise then picker:Raise()end
end
local function addColor(panel,key,y,enabled)
 local U,W=E.ResourceConfigUI,E.ConfigWidgets
 if not(U and U.OpenColor and U.ColorSwatch)then return end
 local field=fields[key]
 W.text(panel,field.label,12,-y-4,10,120)
 local control=U.ColorSwatch(panel,64,20)
 control:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-12,-y-2)
 local function refresh()
  local r,g,b=C.Color(panel.cfg[key],field.default)
  control.swatch:SetVertexColor(r,g,b,1)
  if enabled(panel.cfg)then control:Enable();control:SetAlpha(1)
  else control:Disable();control:SetAlpha(.46)end
 end
 control:SetScript('OnClick',function()
  local cfg=panel.cfg
  if not cfg then return end
  U.OpenColor(id,field,function()if panel.cfg==cfg then refresh()end end,{
   owner=panel,
   get=function()return cfg[key]end,
   set=function(value)if panel.cfg==cfg then setAppearance(panel,key,value)end end,
  })
  placeColorPicker(panel)
 end)
 if U.Tip then U.Tip(control,'Choose '..field.label:lower())end
 panel.refreshers[key]=refresh
end
local function stopAppearanceDrag(panel)
 if not panel.moving then return end
 panel:StopMovingOrSizing()
 panel.moving=nil;panel.moved=true
 if panel.SetUserPlaced then panel:SetUserPlaced(false)end
end
local function createAppearance()
 local W=E.ConfigWidgets
 local panel=CreateFrame('Frame','StormUICombatMeterAppearance',UIParent)
 panel:SetSize(286,480);panel:SetFrameStrata('FULLSCREEN_DIALOG');panel:SetClampedToScreen(true);panel:EnableMouse(true)
 C.SetArrangementPanelAppearance(panel)
 panel:SetMovable(true)
 local header=CreateFrame('Frame',nil,panel);panel.header=header
 header:SetPoint('TOPLEFT',panel,'TOPLEFT',1,-1)
 header:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-28,-1)
 header:SetHeight(28);header:EnableMouse(true);header:RegisterForDrag('LeftButton')
 header:SetScript('OnDragStart',function()panel.moving=true;panel:StartMoving()end)
 header:SetScript('OnDragStop',function()stopAppearanceDrag(panel);placeColorPicker(panel)end)
 W.text(header,'Combat Meter',11,-8,12,225)
 local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton')
 close:SetSize(24,24);close:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-2,-2);close:SetScript('OnClick',function()panel:Hide()end)
 panel.refreshers,panel.edits={},{}
 for index,key in ipairs({'scale','width','rowHeight','rowGap','rows','textSize'})do addRange(panel,key,32+(index-1)*24)end
 addToggle(panel,'showBackground',176)
 addRange(panel,'background',200)
 addChoice(panel,'barTexture',224)
 addChoice(panel,'iconMode',248)
 addToggle(panel,'classColors',272)
 addToggle(panel,'barBorders',296)
 addColor(panel,'barColor',320,function(cfg)return cfg.classColors==false end)
 addRange(panel,'barBorderSize',344)
 addColor(panel,'barBorderColor',368,function(cfg)return cfg.barBorders~=false end)
 addChoice(panel,'readout',392)
 addToggle(panel,'headerOnHover',416)
 if E.ConfigReturnButton then
  local settings=E.ConfigReturnButton(panel,function()return id,'meter_layout'end,132)
  settings:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-12,10)
 end
 panel:SetScript('OnHide',function(self)
  stopAppearanceDrag(self)
  if self.menu and self.menu.anchor and self.menu.anchor:GetParent()==self then E.HideChoiceMenu()end
  if ColorPickerFrame and ColorPickerFrame.stormColorOwner==self then
   ColorPickerFrame.stormColorOwner=nil;ColorPickerFrame:Hide()
  end
  for _,box in ipairs(self.edits)do box:ClearFocus()end
  local visibility=self.visibility
  self.owner,self.cfg,self.apply,self.visibility,self.menu=nil,nil,nil,nil,nil
  if visibility then visibility(false)end
 end)
 UISpecialFrames=UISpecialFrames or {}
 UISpecialFrames[#UISpecialFrames+1]='StormUICombatMeterAppearance'
 panel:Hide()
 return panel
end
function L.ToggleAppearance(owner,cfg,apply,visibility)
 if not E.ConfigWidgets then return end
 local panel=appearance or createAppearance();appearance=panel
 if panel:IsShown()then
  local same=panel.owner==owner
  panel:Hide()
  if same then return end
 end
 panel.owner,panel.cfg,panel.apply,panel.visibility=owner,cfg,apply,visibility
 for _,refresh in pairs(panel.refreshers)do refresh()end
 panel:SetScale(E.GetConfigScale and E.GetConfigScale()or 1)
 if not panel.moved then L.PlaceBeside(panel,owner,nil,8)end
 panel:Show()
 if visibility then visibility(true)end
end
function L.CloseAppearance(owner)
 if appearance and appearance.owner==owner then appearance:Hide()end
end
E.Profiles.RegisterDefaults(id,defaults)
C.defaults[id]=defaults
C.RegisterModule(id,L,schema)
watcher:RegisterEvent('PLAYER_LOGIN')
watcher:SetScript('OnEvent',function(self,event)
 if event=='PLAYER_LOGIN'then
  self:UnregisterEvent(event)
  ready=true
 end
 if event=='PLAYER_LOGOUT'then
  if E.CombatMeter then E.CombatMeter.SaveHistory()end
 else L.ApplySettings(event)end
end)
end
