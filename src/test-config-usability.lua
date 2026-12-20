-- Exercise the config window entry point and the actual General controls.
local Frame = {}
Frame.__index = Frame
local function noop()end
for _, method in ipairs({
    'SetAllPoints', 'SetAutoFocus', 'SetClampedToScreen', 'SetFrameStrata',
    'SetHitRectInsets', 'SetHorizontalScroll', 'SetJustifyH',
    'SetJustifyV', 'SetMovable', 'SetOrientation', 'SetScrollChild', 'SetTexCoord',
    'SetTexture', 'SetValueStep', 'SetVerticalScroll', 'SetWordWrap',
    'EnableMouseWheel', 'RegisterEvent', 'RegisterForClicks', 'RegisterForDrag',
}) do Frame[method] = noop end

function Frame:Fire(event,...)
    if self.scripts[event] then self.scripts[event](self,...)end
    for _, hook in ipairs(self.hooks[event] or {})do hook(self,...)end
end
function Frame:SetScript(event,handler)self.scripts[event]=handler end
function Frame:GetScript(event)return self.scripts[event]end
function Frame:HookScript(event,handler)
    local hooks=self.hooks[event] or {}
    self.hooks[event]=hooks
    hooks[#hooks+1]=handler
end
function Frame:SetPoint(...)self.point=self.point or {...}end
function Frame:GetPoint()return unpack(self.point or {})end
function Frame:ClearAllPoints()self.point=nil end
function Frame:GetParent()return self.parent end
function Frame:SetSize(width,height)self.width,self.height=width,height end
function Frame:SetWidth(width)self.width=width end
function Frame:SetHeight(height)self.height=height end
function Frame:GetWidth()return self.width end
function Frame:GetHeight()return self.height end
function Frame:GetFrameLevel()return self.level or 1 end
function Frame:SetFrameLevel(level)self.level=level end
function Frame:SetScale(scale)self.scale=scale end
function Frame:GetScale()return self.scale or 1 end
function Frame:Show()if not self.shown then self.shown=true;self:Fire('OnShow')end end
function Frame:Hide()if self.shown then self.shown=false;self:Fire('OnHide')end end
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:SetAlpha(alpha)self.alpha=alpha end
function Frame:EnableMouse(enabled)self.mouse=enabled end
function Frame:Enable()self.enabled=true end
function Frame:Disable()self.enabled=false end
function Frame:SetChecked(checked)self.checked=checked end
function Frame:GetChecked()return self.checked end
function Frame:SetFont(path,size)self.font,self.fontSize=path,size end
function Frame:SetText(text)
    if self.text~=text then self.text=text;self:Fire('OnTextChanged')end
end
function Frame:GetText()return self.text or ''end
function Frame:GetStringWidth()return #self:GetText()*(self.fontSize or 11)*.55 end
function Frame:SetTextColor(...)self.ink={...}end
function Frame:SetTextInsets(...)self.insets={...}end
function Frame:SetBackdrop(backdrop)self.backdrop=backdrop end
function Frame:SetBackdropColor(...)self.fill={...}end
function Frame:SetBackdropBorderColor(...)self.border={...}end
function Frame:GetBackdropColor()return unpack(self.fill)end
function Frame:GetBackdropBorderColor()return unpack(self.border)end
function Frame:SetVertexColor(...)self.tint={...}end
function Frame:SetMinMaxValues(low,high)self.low,self.high=low,high end
function Frame:SetValue(value)
    value=math.max(self.low,math.min(self.high,value))
    if self.value~=value then self.value=value;self:Fire('OnValueChanged',value)end
end
function Frame:GetValue()return self.value end
function Frame:SetFocus()self.focused=true;self:Fire('OnEditFocusGained')end
function Frame:ClearFocus()
    if self.focused then self.focused=false;self:Fire('OnEditFocusLost')end
end
function Frame:CreateTexture()return CreateFrame('Texture',nil,self)end
function Frame:CreateFontString()return CreateFrame('FontString',nil,self)end
function Frame:SetThumbTexture()self.thumb=self:CreateTexture()end
function Frame:GetThumbTexture()return self.thumb end
function Frame:SetHighlightTexture(texture)
    self.highlight=type(texture)=='string' and self:CreateTexture() or texture
end
function Frame:GetHighlightTexture()return self.highlight end
function Frame:GetFontString()
    if not self.caption then self.caption=self:CreateFontString()end
    return self.caption
end
function Frame:SetFontString(caption)self.caption=caption end
function CreateFrame(_,name,parent)
    local frame=setmetatable({parent=parent,shown=true,enabled=true,scripts={},hooks={}},Frame)
    if name then _G[name]=frame end
    return frame
end
function InCombatLockdown()return false end
UIParent=CreateFrame('Frame')
UIParent:SetSize(1024,768)
EpochModsStormscionDB={}

local active,stamp,lastAction,lastMessage='Personal'
local backups={}
local P={
    Info=function()return active,false,'Test-Realm'end,
    List=function()return {active,'Unused'}end,
    CanUndo=function()return true end,
    BeginCustomEdit=noop,EndCustomEdit=noop,
    SetupValues=function()return {}end,
    LastCustom=function()return stamp,stamp and 7 end,
    ResetBackups=function()return backups end,
    Reset=function()lastAction='reset';return true end,
    RestoreResetBackup=function(index)lastAction=index;return true end,
    RestoreCustom=function(revision)lastAction=revision;return true end,
    SaveCustom=function()stamp='2026-12-20 09:00';return true end,
    New=function(name)
        if name==''then return false,'Enter a profile name.'end
        lastAction='new';active=name;return true
    end,
    Rename=function(name)lastAction='rename';active=name;return true end,
}
local settings={cooldowns={width=73,mode=2,flash=true}}
local E={Profiles=P,setupSavedVariablesReady=true,
    OpenLayoutSharing=function()lastAction='share'end,
    Settings=function(module)return settings[module]end,
    CPA={Get=function(module,key,fallback)
        local value=settings[module] and settings[module][key]
        if value~=nil then return value end
        return fallback
    end,schemas={cooldowns={noMaster=true,hideFocusPreview=true,sections={{title='Numbers',fields={
        {key='width',type='range',label='Width',min=1,max=100,default=50},
        {key='mode',type='select',label='Mode',default=1,options={'Default','Custom'}},
        {key='flash',type='toggle',label='Show warning',default=false},
    }}}}}},
    Print=function(message)lastMessage=message end,
}
EpochModsStormscion=E
dofile('epoch-mods-fonts.lua')
dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-config.lua')
dofile('epoch-mods-config-focus-samples.lua')
dofile('epoch-mods-config-focus.lua')
dofile('epoch-mods-general-ui.lua')
dofile('epoch-mods-ui-search.lua')
dofile('epoch-mods-config-search.lua')
EpochModsStormscionDB=nil
assert(not E.ReducedMotion() and not E.HigherContrast() and not E.ConfigCompact())
assert(E.GetConfigScalePercent()==67 and E.GetConfigTextScalePercent()==100)
EpochModsStormscionDB={reducedMotion='false',higherContrast=1,configCompact={},configScalePercent=math.huge,configTextScalePercent=999}
assert(not E.ReducedMotion() and not E.HigherContrast() and not E.ConfigCompact())
assert(E.GetConfigScalePercent()==67 and E.GetConfigTextScalePercent()==100)
assert(not E.SetReducedMotion('true') and not E.SetConfigScalePercent(math.huge) and not E.SetConfigTextScalePercent(101))
EpochModsStormscionDB={}
E.OpenConfig()
local window=E.configWindow
local page=window.pages[1]
local rail=page.generalFocus
assert(window.backdrop.edgeSize>0 and page.profile.backdrop.edgeSize>0)
assert(#page.searchGroups==4 and page.generalSamples.Profiles and page.generalSamples.Readability)
assert(not page.generalSamples['Window and minimap'] and not page.generalSamples['Configuration scale'])
assert(page.profile:IsShown() and not page.center:IsShown() and not page.configScaleEdit:IsShown())
assert(page.profile:GetText()=='Personal' and not page.customSetup.enabled)
assert(page.profileStatus:GetText():find('No saved setup',1,true))
assert(page.shareLayout:GetText()=='Share layout' and page.shareLayout:IsShown())
page.shareLayout:Fire('OnClick')
assert(lastAction=='share')

local name=page.profileName
name:SetFocus()
name:Fire('OnEnterPressed')
assert(name.focused and lastMessage=='Enter a profile name.')
name:SetText('New profile')
name:Fire('OnEnterPressed')
assert(lastAction=='new' and page.profile:GetText()=='New profile' and name:GetText()=='' and not name.focused)
name:SetText('Renamed')
page.renameProfile:Fire('OnClick')
assert(lastAction=='rename' and page.profile:GetText()=='Renamed')

local function recovery()
    page.recovery:Fire('OnClick')
    return EpochModsResourceChoices
end
local menu=recovery()
assert(#menu.options==1 and menu.buttons[1]:GetText()=='Reset setup…')
menu.buttons[1]:Fire('OnClick')
local confirm=E.profileConfirm
assert(confirm.title:GetText()=='Reset setup?')
confirm.no:Fire('OnClick')
assert(not confirm:IsShown() and lastAction=='rename')
recovery().buttons[1]:Fire('OnClick')
confirm.yes:Fire('OnClick')
assert(lastAction=='reset')
backups={{value=23,label='2026-12-20 · Renamed'}}
menu=recovery()
assert(not menu.buttons[2].enabled and menu.buttons[3]:GetText()==backups[1].label)
menu.buttons[3]:Fire('OnClick')
confirm.yes:Fire('OnClick')
assert(lastAction==23)
page.saveSetup:Fire('OnClick')
assert(page.customSetup.enabled and page.profileStatus:GetText():find(stamp,1,true))
page.customSetup:Fire('OnClick')
confirm.yes:Fire('OnClick')
assert(lastAction==7)
P.draft={}
E.RefreshProfileControls()
assert(not page.recovery.enabled and not page.customSetup.enabled and not page.shareLayout.enabled and page.profileStatus:GetText():find('Finish',1,true))
P.draft=nil

rail.buttons[2]:Fire('OnClick')
assert(page.center:IsShown() and not page.profile:IsShown())
rail.buttons[3]:Fire('OnClick')
assert(page.fontChoice:IsShown() and not page.center:IsShown())
assert(page.fontStatus:GetText()=='' and page.fontChoice:GetText()=='Friz Quadrata')
page.fontChoice:Fire('OnClick')
EpochModsResourceChoices.buttons[3]:Fire('OnClick')
assert(page.fontChoice:GetText()=='Arial Narrow' and page.fontStatus:GetText()=='In game until restart: Friz Quadrata')
assert(name.font==[[Fonts\ARIALN.TTF]] and E.GetUIFont().id=='friz')
assert(E.SetUIFont('friz') and name.font==[[Fonts\FRIZQT__.TTF]] and page.fontStatus:GetText()=='')
assert(page.textScale:GetText()=='100%' and name.fontSize==11)
page.textScale:Fire('OnClick')
EpochModsResourceChoices.buttons[3]:Fire('OnClick')
assert(page.textScale:GetText()=='120%' and name.fontSize==13 and E.GetConfigScalePercent()==67)
local example=page.generalSamples.Readability.labels[2]
assert(example.fontSize==23 and example.font==name.font)

local function clickCheck(control,value)
    control:SetChecked(value)
    control:Fire('OnClick')
end
local windowBorder=window.border[1]
local normalBorder=page.configScaleEdit.border[1]
clickCheck(page.higherContrast,true)
assert(E.HigherContrast() and window.border[1]>windowBorder and page.configScaleEdit.border[1]>normalBorder)
assert(window.fill[1]<.04 and page.generalSamples.Readability.border[1]>.7 and example.ink[1]==1)
clickCheck(page.higherContrast,false)
assert(not E.HigherContrast() and window.border[1]==windowBorder and page.configScaleEdit.border[1]==normalBorder)

local sample=E.CreateConfigSample(UIParent,420,117)
local inspector=E.AttachConfigPreviewControls(sample)
E.DisplayConfigInspector(inspector,'cooldowns',{id='cooldown_numbers'})
inspector.play:Fire('OnClick')
assert(inspector.playing and inspector:GetScript('OnUpdate'))
clickCheck(page.reducedMotion,true)
assert(E.ReducedMotion() and not inspector.playing and not inspector:GetScript('OnUpdate'))
assert(inspector.play:GetText()=='Next state' and not sample.sampleClock)
inspector.play:Fire('OnClick')
assert(sample.sampleScene=='combat' and not inspector:GetScript('OnUpdate'))
clickCheck(page.reducedMotion,false)
assert(not E.ReducedMotion() and inspector.play:GetText()=='Play')

local scale=page.configScaleEdit
local slider=page.configScale
assert(scale:IsShown() and page.fontChoice:IsShown())
local resting=scale.border
scale:SetFocus()
local focused=scale.border
assert(focused[1]>resting[1] and scale.insets[3]==scale.insets[4])
scale:SetText('1e999')
scale:Fire('OnEnterPressed')
assert(scale.focused and scale.uiNumericError and scale.border[1]>focused[1] and E.GetConfigScalePercent()==67)
scale:Fire('OnEscapePressed')
assert(not scale.focused and not scale.uiNumericError and scale:GetText()=='67' and scale.border[1]==resting[1])
scale:SetFocus()
scale:SetText('120')
scale:Fire('OnEnterPressed')
assert(E.GetConfigScalePercent()==100 and scale:GetText()=='100' and not scale.focused)
scale:SetFocus()
scale:SetText('bad')
scale:Fire('OnEnterPressed')
assert(scale.uiNumericError)
slider:Fire('OnMouseDown','LeftButton')
slider:SetValue(56)
assert(scale:GetText()=='56' and not scale.uiNumericError and E.GetConfigScalePercent()==100)
slider:Fire('OnMouseUp','LeftButton')
assert(E.GetConfigScalePercent()==56 and window:GetScale()==.56)
slider:Fire('OnMouseDown','LeftButton')
slider:SetValue(80)
rail.buttons[1]:Fire('OnClick')
assert(E.GetConfigScalePercent()==56 and scale:GetText()=='56')
window.search:SetText('diagnostics')
window.search:Fire('OnEnterPressed')
assert(rail.selected==4 and page.diagnostics:IsShown() and not page.minimap:IsShown())
window.search:SetText('setup backup')
window.search:Fire('OnEnterPressed')
assert(rail.selected==1 and page.recovery:IsShown())
window.search:SetText('reduced motion')
window.search:Fire('OnEnterPressed')
assert(rail.selected==3 and page.reducedMotion:IsShown())

local tabHeight=window.tabs[1]:GetHeight()
local _,_,_,_,regularTop=page.fontChoice:GetPoint()
clickCheck(page.compactView,true)
local _,_,_,_,compactTop=page.fontChoice:GetPoint()
assert(E.ConfigCompact() and window.tabs[1]:GetHeight()<tabHeight and compactTop>regularTop)
assert(page.textScale:GetText()=='120%' and scale:GetText()=='56')
assert(E.SetConfigScalePercent(50) and E.SelectConfigPage('cooldowns') and E.ConfigStacked())
local controls=window.pages[window.selectedTab].controls
local width,mode,flash=controls[1],controls[2],controls[3]
local _,_,_,_,compactY=mode:GetPoint()
assert(width.edit:GetText()=='73' and mode.input:GetText()=='Custom' and flash.input:GetChecked())
assert(E.SetConfigCompact(false))
local _,_,_,_,regularY=mode:GetPoint()
assert(regularY<compactY and mode:IsShown() and width:IsShown() and flash:IsShown())
assert(width.edit:GetText()=='73' and mode.input:GetText()=='Custom' and flash.input:GetChecked())
assert(settings.cooldowns.width==73 and settings.cooldowns.mode==2 and settings.cooldowns.flash)

for _,panelScale in ipairs({50,100})do
    assert(E.SetConfigScalePercent(panelScale) and window:GetScale()==panelScale/100)
    for _,alternateStyle in ipairs({false,true})do
        assert(E.SetHigherContrast(alternateStyle) and E.SetConfigCompact(alternateStyle))
        for _,choice in ipairs(E.fontChoices)do
            assert(E.SetUIFont(choice.id) and width.edit.font==choice.path and width.edit.fontSize==13)
            assert(width.edit:GetText()=='73' and mode.input:GetText()=='Custom' and flash.input:GetChecked())
        end
    end
end
assert(not E.ConfigStacked())
UIParent:SetSize(760,540)
window:Fire('OnEvent','DISPLAY_SIZE_CHANGED')
assert(window:GetScale()<1 and window:GetScale()>.7 and width.edit:GetText()=='73')
assert(E.SetConfigTextScalePercent(100) and width.edit.fontSize==11)

EpochModsStormscionDB.favoriteSettings={['general/General/Interface font']=true,['general/General/Configuration scale']=true}
window.search:SetText('favorites')
local result=window.searchResults.rows[1]
local second=window.searchResults.rows[2]
assert(result.entry.label=='Readability' and (not second or not second.entry))
result:Fire('OnClick','RightButton')
assert(not result.entry and not next(EpochModsStormscionDB.favoriteSettings))
print('Config usability passed preferences, live text and contrast, motion, compact values, search, profiles and sharing')
-- Exercise the actual setup chooser, its pooled controls and draft preview dispatch.
function Frame:SetTexture(path)self.texture=path end
Frame.SetStatusBarColor,Frame.SetStatusBarTexture,Frame.SetDrawLayer=noop,noop,noop
function Frame:SetDrawLayer(layer)self.layer=layer end
E.CPA.RegisterEscapeWindow=noop
dofile('epoch-mods-setup.lua')
dofile('epoch-mods-setup-ui.lua')
local S=E.Setup
local toggled={}
S.Begin=function()S.active=true;P.draft={data={}};return true end
S.ClosePreviews=noop
S.Available=function()return true end
S.Enabled=function(id)return toggled[id]==true end
S.SetEnabled=function(id,value)toggled[id]=value;S.Refresh();return true end
S.ResourceDisplayMode=function()return 'essential'end
local calls={}
E.PlayerFrame={PreviewUI={RenderEmbedded=function()calls.player=true end}}
E.Nameplates={RenderEmbedded=function()calls.plates=true end}
E.RenderResourceConfigSample=function()calls.resources=true;return true end
E.GroupFramesLoader={RenderPreview=function(_,_,_,kind)calls.group=kind;return true end}
E.Nearby={SampleRows={{name='Broken Tooth',kind='rare',icon='Ability_Hunter_EagleEye',label='Rare creature'}}}
E.PlayerAuras={RenderEmbedded=function(_,section)calls[section.title]=true;return true end}
assert(E.OpenSetup())
local setup=S.window
for _,item in ipairs(S.items)do
 local row=setup.rows[item.id]
 if row then
  assert(row.focus.art.texture and row.check.label:GetText()=='Off',item.id)
  row.focus:Fire('OnClick')
  assert(setup.selectedItem==item and not toggled[item.id] and setup.sample:IsShown(),item.id)
  row.check:Fire('OnClick')
  assert(toggled[item.id] and row.check.label:GetText()=='On',item.id)
 end
end
assert(calls.player and calls.plates and calls.resources and calls.group=='party' and calls.Buffs and calls.Debuffs)
assert(setup.arrange:GetPoint()=='TOPRIGHT')
E.QuestingLoader={MapOffers=function()return true end,MapClustering=function()return 1 end,
 PinSize=function()return 14 end,MapPinScale=function()return 100 end,
 art=setmetatable({},{__index=function(_,k)return 'pin-'..k end})}
settings.questing={enabled=true}
for _,previous in ipairs({'bags','minimapControls','bags'})do
 setup.rows[previous].focus:Fire('OnClick')
 setup.rows.questing.focus:Fire('OnClick')
 local maps,pins=0,0
 for i=1,setup.sample.textureCount do
  local t=setup.sample.textures[i]
  if t.texture:find('Elwynn6')then assert(t.layer=='BORDER');maps=maps+1
  elseif t.texture:find('^pin%-')then assert(t.layer=='OVERLAY');pins=pins+1 end
 end
 assert(maps==2 and pins==16,previous..' maps '..maps..' pins '..pins)
end
function Frame:GetTexture()return self.texture end
function Frame:SetParent(parent)self.parent=parent end
function Frame:GetCenter()return 0,0 end
function Frame:GetEffectiveScale()return 1 end
local cursorX,cursorY=30,18
function GetCursorPosition()return cursorX,cursorY end
E.CPA.RegisterModule=noop
P.RegisterDefaults=noop
dofile('epoch-mods-radial-rings.lua')
setup.rows.rings.focus:Fire('OnClick')
local wheel=setup.sample.ringSample
assert(wheel.selected==1 and wheel.mesh.slices[1]:IsShown())
wheel:Fire('OnEnter')
assert(wheel.selected==2 and wheel.centerIcon.texture==wheel.tiles[2].icon.texture)
cursorX,cursorY=0,0;wheel:Fire('OnUpdate')
assert(not wheel.selected and not wheel.centerIcon:IsShown())
wheel:Fire('OnLeave')
assert(wheel.selected==1 and not wheel:GetScript('OnUpdate'))
wheel:Fire('OnEnter')
setup.rows.bags.focus:Fire('OnClick')
assert(not wheel:IsShown()and not wheel:GetScript('OnUpdate'))
print('PASS: setup icons, row selection, independent toggles and draft renderers')
