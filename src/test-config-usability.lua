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
function Frame:SetScale(scale)self.scale=scale end
function Frame:GetScale()return self.scale or 1 end
function Frame:Show()if not self.shown then self.shown=true;self:Fire('OnShow')end end
function Frame:Hide()if self.shown then self.shown=false;self:Fire('OnHide')end end
function Frame:IsShown()return self.shown end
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
function Frame:GetStringWidth()return #self:GetText()*6 end
function Frame:SetTextColor(...)self.ink={...}end
function Frame:SetTextInsets(...)self.insets={...}end
function Frame:SetBackdrop(backdrop)self.backdrop=backdrop end
function Frame:SetBackdropColor(...)self.fill={...}end
function Frame:SetBackdropBorderColor(...)self.border={...}end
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
local fonts={{id='standard',label='Standard',path='Standard.ttf'},{id='other',label='Other',path='Other.ttf'}}
local font=fonts[1]
local E={Profiles=P,fontChoices=fonts,
    GetUIFont=function()return font end,
    GetUIFontPath=function()return font.path end,
    CreateConfigSample=function(parent,width,height)
        local frame=CreateFrame('Frame',nil,parent);frame:SetSize(width,height);return frame
    end,
    RefreshGeneralSample=noop,
    Print=function(message)lastMessage=message end,
}
EpochModsStormscion=E
dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-config.lua')
dofile('epoch-mods-config-focus.lua')
dofile('epoch-mods-general-ui.lua')
dofile('epoch-mods-ui-search.lua')
dofile('epoch-mods-config-search.lua')
E.OpenConfig()
local window=E.configWindow
local page=window.pages[1]
local rail=page.generalFocus
assert(window.backdrop.edgeSize>0 and page.profile.backdrop.edgeSize>0)
assert(#page.searchGroups==4 and page.generalSamples.Profiles and page.generalSamples['Interface font'])
assert(not page.generalSamples['Window and minimap'] and not page.generalSamples['Configuration scale'])
assert(page.profile:IsShown() and not page.center:IsShown() and not page.configScaleEdit:IsShown())
assert(page.profile:GetText()=='Personal' and not page.customSetup.enabled)
assert(page.profileStatus:GetText():find('No saved setup',1,true))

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
assert(not page.recovery.enabled and not page.customSetup.enabled and page.profileStatus:GetText():find('Finish',1,true))
P.draft=nil

rail.buttons[2]:Fire('OnClick')
assert(page.center:IsShown() and not page.profile:IsShown())
rail.buttons[3]:Fire('OnClick')
assert(page.fontChoice:IsShown() and not page.center:IsShown())
assert(page.fontStatus:GetText()=='' and page.fontChoice:GetText()==font.label)
EpochModsStormscionDB.pendingUIFont='other'
window.RefreshFontChoices()
assert(page.fontChoice:GetText()=='Other' and page.fontStatus:GetText()=='Current font: Standard')
font=fonts[2]
EpochModsStormscionDB.pendingUIFont=nil
E.RefreshConfigFonts()
assert(name.font=='Other.ttf' and page.fontStatus:GetText()=='')

rail.buttons[4]:Fire('OnClick')
local scale=page.configScaleEdit
local slider=page.configScale
assert(scale:IsShown() and not page.fontChoice:IsShown())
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
assert(rail.selected==2 and page.diagnostics:IsShown())
window.search:SetText('setup backup')
window.search:Fire('OnEnterPressed')
assert(rail.selected==1 and page.recovery:IsShown())
print('Config usability passed shared controls, General search, profile recovery, font and scale')
