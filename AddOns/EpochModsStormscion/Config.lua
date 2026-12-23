local E = EpochModsStormscion
local U = {}
E.UIControls = U

local white = [[Interface\Buttons\WHITE8X8]]
local fieldBackdrop = {bgFile=white, edgeFile=white, edgeSize=1.5}
local fieldBorder = {.56, .50, .39, .95}
local roundedField = {bgFile=white, insets={left=1,right=1,top=1,bottom=1}}
local focusBorder = {.62, .86, 1, 1}
local errorColor = {1, .57, .46, 1}
local contrastFill = {.015, .02, .028, 1}
local contrastBorder = {.72, .82, .90, 1}
local contrastFocus = {1, .90, .54, 1}
local contrastError = {1, .69, .62, 1}
local thumbColor = {.70, .88, .96, 1}
local contrastThumb = {1, .93, .67, 1}
local activeThumb = {.92, .98, 1, 1}
local contrastActiveThumb = {1, 1, 1, 1}
local textTones = {
    ink = {{.95, .96, .97, 1}, {1, 1, 1, 1}},
    muted = {{.77, .81, .85, 1}, {.88, .92, .96, 1}},
    accent = {{1, .85, .54, 1}, {1, .91, .63, 1}},
    error = {errorColor, contrastError},
}
local colors = setmetatable({}, {__mode='k'})

local function higherContrast()
    return E.HigherContrast and E.HigherContrast()
end

local function applyColor(region, method, rgba)
    if method == 'SetBackdropBorderColor' and region.stormTrim then
        E.CPA.SetPanelBorderColor(region, unpack(rgba))
    else region[method](region, unpack(rgba)) end
end
function U.ThemeColor(region, method, normal, contrast)
    local styles = colors[region]
    if not styles then styles = {}; colors[region] = styles end
    local style = styles[method]
    if not style then style = {}; styles[method] = style end
    style[1], style[2] = normal, contrast
    applyColor(region, method, higherContrast() and contrast or normal)
end

function U.TextTone(region, tone, normal)
    local style = textTones[tone]
    U.ThemeColor(region, 'SetTextColor', normal or style[1], style[2])
end

function U.RefreshContrast()
    local index = higherContrast() and 2 or 1
    for region, styles in pairs(colors) do
        for method, style in pairs(styles) do applyColor(region, method, style[index]) end
    end
end

function U.ThemeBackdrop(widget, fill, border, contrastRim)
    U.ThemeColor(widget, 'SetBackdropColor', fill, contrastFill)
    U.ThemeColor(widget, 'SetBackdropBorderColor', border, contrastRim or contrastBorder)
end

function U.ClearTheme(widget)
    colors[widget] = nil
end

function U.StyleField(widget)
    if E.CPA and E.CPA.GradientBorder then
        widget:SetBackdrop(roundedField)
        E.CPA.GradientBorder(widget, 6)
    else widget:SetBackdrop(fieldBackdrop) end
    U.ThemeBackdrop(widget, {.055, .075, .095, 1}, fieldBorder)
end

local function updateEditBorder(edit)
    if not edit.uiFieldStyled then return end
    local color = edit.uiNumericError and errorColor or edit.uiFieldFocused and focusBorder or fieldBorder
    local contrast = edit.uiNumericError and contrastError or edit.uiFieldFocused and contrastFocus or contrastBorder
    U.ThemeColor(edit, 'SetBackdropBorderColor', color, contrast)
end

function U.StyleEditBox(edit)
    U.StyleField(edit)
    local firstStyle = not edit.uiFieldStyled
    edit.uiFieldStyled = true
    if edit.HasFocus then
        local focus = edit:HasFocus()
        edit.uiFieldFocused = focus == true or focus == 1
    end
    U.TextTone(edit, edit.uiNumericError and 'error' or 'ink')
    edit:SetTextInsets(7, 7, 0, 0)
    edit:SetJustifyH(edit.uiNumberBound and 'CENTER' or 'LEFT')
    edit:SetJustifyV('MIDDLE')
    updateEditBorder(edit)
    if not firstStyle then return end
    edit:HookScript('OnEditFocusGained', function(self)
        self.uiFieldFocused = true
        updateEditBorder(self)
    end)
    local function unfocus(self)
        self.uiFieldFocused = nil
        updateEditBorder(self)
    end
    edit:HookScript('OnEditFocusLost', unfocus)
    edit:HookScript('OnHide', unfocus)
end

local function updateThumb(slider)
    local thumb = slider.uiStyledThumb
    if not thumb then return end
    local active = slider.uiThumbHovered or slider.uiThumbDragging
    U.ThemeColor(thumb, 'SetVertexColor', active and activeThumb or thumbColor,
        active and contrastActiveThumb or contrastThumb)
end

function U.SliderThumb(slider, width, height)
    local old = slider.uiStyledThumb
    if not old or old ~= slider:GetThumbTexture() then slider:SetThumbTexture(white) end
    local thumb = slider:GetThumbTexture()
    if not thumb then return end
    if old and old ~= thumb then U.ClearTheme(old) end
    slider.uiStyledThumb = thumb
    thumb:SetSize(width, height)
    updateThumb(slider)
    if slider.uiThumbHooked then return end
    slider.uiThumbHooked = true
    slider:HookScript('OnEnter', function(self)
        self.uiThumbHovered = true
        updateThumb(self)
    end)
    local function clearHover(self)
        self.uiThumbHovered = nil
        updateThumb(self)
    end
    slider:HookScript('OnLeave', clearHover)
    slider:HookScript('OnHide', clearHover)
end

function U.Slider(parent, name, thumbWidth, thumbHeight)
    local slider = CreateFrame('Slider', name, parent)
    slider:SetOrientation('HORIZONTAL')
    slider:EnableMouse(true)
    U.SliderThumb(slider, thumbWidth or 8, thumbHeight or 16)
    local track = slider:CreateTexture(nil, 'BACKGROUND')
    track:SetTexture(white)
    track:SetPoint('LEFT', slider, 'LEFT')
    track:SetPoint('RIGHT', slider, 'RIGHT')
    track:SetHeight(4)
    U.ThemeColor(track, 'SetVertexColor', {.31, .43, .51, 1}, {.64, .75, .84, 1})
    return slider
end

function U.Scrollbar(slider, width, height)
    slider:SetOrientation('VERTICAL')
    slider:SetSize(width, height)
    U.SliderThumb(slider, math.max(1, width - 4), math.max(1, math.min(24, height - 4)))
    -- A narrow scroll track needs straight edges throughout its travel.
    slider:SetBackdrop(fieldBackdrop)
    U.ThemeBackdrop(slider, {.055, .075, .095, 1}, fieldBorder)
end

function U.ClearNumericError(edit)
    if not edit.uiNumericError then return end
    edit.uiNumericError = nil
    U.TextTone(edit, 'ink')
    updateEditBorder(edit)
end

function U.BindNumber(edit, commit, restore)
    if not edit.uiNumberBound then
        edit.uiNumberBound = true
        edit:HookScript('OnEditFocusGained', U.ClearNumericError)
        edit:HookScript('OnTextChanged', function(self, userInput)
            if userInput == true or userInput == 1 then U.ClearNumericError(self) end
        end)
        edit:HookScript('OnHide', U.ClearNumericError)
    end
    if edit.uiFieldStyled then edit:SetJustifyH('CENTER') end
    edit:SetScript('OnEnterPressed', function(self)
        local value = tonumber(self:GetText())
        if not value or value ~= value or math.abs(value) == math.huge then
            self.uiNumericError = 'Enter a number, or press Escape to restore the current value.'
            U.TextTone(self, 'error')
            updateEditBorder(self)
            return
        end
        U.ClearNumericError(self)
        if commit(value) == false then return end
        self:ClearFocus()
    end)
    edit:SetScript('OnEscapePressed', function(self)
        U.ClearNumericError(self)
        restore()
        self:ClearFocus()
    end)
end

function U.BindSliderRelease(slider, onBegin, onFinish)
    local holding, previousUpdate
    local watchRelease
    local function finish(control, apply)
        if not holding then return end
        holding = nil
        if control:GetScript('OnUpdate') == watchRelease then control:SetScript('OnUpdate', previousUpdate) end
        previousUpdate = nil
        control.uiThumbDragging = nil
        updateThumb(control)
        onFinish(control, apply)
    end
    watchRelease = function(control, elapsed)
        if previousUpdate then previousUpdate(control, elapsed) end
        local down = IsMouseButtonDown('LeftButton')
        if down ~= true and down ~= 1 then finish(control, true) end
    end
    slider:SetScript('OnMouseDown', function(self, button)
        if button ~= 'LeftButton' or holding then return end
        holding = true
        self.uiThumbDragging = true
        updateThumb(self)
        onBegin()
        if holding and IsMouseButtonDown then
            previousUpdate = self:GetScript('OnUpdate')
            self:SetScript('OnUpdate', watchRelease)
        end
    end)
    slider:SetScript('OnMouseUp', function(self, button)
        if button == 'LeftButton' then finish(self, true) end
    end)
    slider:HookScript('OnHide', function(self) finish(self, false) end)
end

-- Lazy, original-3.3.5 configuration window for the modular companion.
local E = EpochModsStormscion
if not E then return end
local controls = E.UIControls
local function registerEscape(frame, name)
    if E.CPA and E.CPA.RegisterEscapeWindow then
        E.CPA.RegisterEscapeWindow(frame)
    else
        local menus=UIMenus or UISpecialFrames or {}
        if not UIMenus then UISpecialFrames=menus end
        menus[#menus+1]=name
    end
end
local FONT = [[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local HELP_TEXT={.89,.92,.95,1}
local TOGGLE_ICON = [[Interface\Buttons\UI-CheckBox-Check]]
local WHITE = [[Interface\Buttons\WHITE8X8]]
local HELP_BACKDROP={bgFile=WHITE,edgeFile=WHITE,edgeSize=1,
    insets={left=1,right=1,top=1,bottom=1}}
local function setHelpBackdrop(frame)
    if E.CPA and E.CPA.SetPanelAppearance then
        E.CPA.SetPanelAppearance(frame,'popup',1)
        return
    end
    frame:SetBackdrop(HELP_BACKDROP)
    controls.ThemeBackdrop(frame,{.045,.055,.075,1},{.46,.57,.65,1})
end
local function themePanel(frame)
    if frame.stormTrim and not frame.stormTrim.hidden then return end
    if frame.GetBackdropColor and frame.GetBackdropBorderColor then
        controls.ThemeBackdrop(frame,{frame:GetBackdropColor()},{frame:GetBackdropBorderColor()})
    end
end
local WINDOW_WIDTH=935
local ACTION_WIDTH,ACTION_HEIGHT,ACTION_GAP=28,24,5
local SCALE_MIN,SCALE_MAX,SCALE_DEFAULT=50,100,67
local function clampScalePercent(value)
    return math.max(SCALE_MIN,math.min(SCALE_MAX,math.floor(value+.5)))
end
local function validScale(value)
    return value and value==value and math.abs(value)~=math.huge
end
local function compactView()return E.ConfigCompact and E.ConfigCompact()end
function E.ConfigStacked()
    local window=E.configWindow
    if not window or not window.scroll then return false end
    local scale=window.GetScale and window:GetScale() or E.GetConfigScale()
    return window.scroll:GetWidth()*scale<430
end
function E.GetConfigScalePercent()
    local value=tonumber(EpochModsStormscionDB and EpochModsStormscionDB.configScalePercent)
    return validScale(value) and clampScalePercent(value) or SCALE_DEFAULT
end
function E.GetConfigScale()
    -- 100% preserves the old screen-fit scale; the preference affects only
    -- our config frames, never UIParent, FontStrings, or gameplay meters.
    local fit=1
    if UIParent.GetWidth and UIParent.GetHeight then
        fit=math.min(1,math.max(.1,(UIParent:GetWidth()-28)/WINDOW_WIDTH),math.max(.1,(UIParent:GetHeight()-28)/690))
    end
    return fit*E.GetConfigScalePercent()/100
end
function E.ApplyConfigScale()
    local window=E.configWindow
    if window then
        if window.movingConfig then window.pendingScale=true
        else window:SetScale(E.GetConfigScale())end
        if window.RefreshScaleControls then window.RefreshScaleControls()end
        local stacked=E.ConfigStacked()
        local page=window.pages and window.pages[window.selectedTab]
        if window.stacked~=stacked then
            window.stacked=stacked
            if page and page.refresh then page.refresh()end
        end
    end
    if E.ApplyResourceConfigScale then E.ApplyResourceConfigScale()end
    if E.Interface and E.Interface.ApplyActionBarEditorScale then E.Interface.ApplyActionBarEditorScale()end
    local rack=E.GearRack or E.ItemRackIntegration
    if rack and rack.ScaleTrinketEditor then rack.ScaleTrinketEditor()end
    if E.ApplyChoiceMenuScale then E.ApplyChoiceMenuScale()end
    if E.Diagnostics and E.Diagnostics.window then E.Diagnostics.window:SetScale(E.GetConfigScale())end
end
function E.SetConfigScalePercent(value)
    value=tonumber(value);if not validScale(value) then return false end
    EpochModsStormscionDB=EpochModsStormscionDB or{}
    EpochModsStormscionDB.configScalePercent=clampScalePercent(value)
    E.ApplyConfigScale();return true
end
local fontTargets=setmetatable({},{__mode='k'})
local autoButtons=setmetatable({},{__mode='k'})
local function selectedFont()
    if E.GetConfigFont then return E.GetConfigFont().path end
    return E.GetUIFontPath and E.GetUIFontPath()or FONT
end
local function fontSize(size)return E.ConfigFontSize and E.ConfigFontSize(size)or size end
local function labelWidth(region,label)
    local width=region and region.GetStringWidth and region:GetStringWidth()
    return math.ceil(width and width>0 and width or #(label or'')*6)
end
local function fitButton(button)
    button:SetWidth(math.max(54,labelWidth(button:GetFontString(),button:GetText())+26))
end
local function font(region,size,flags,fixedSize)
    if not region then return end
    size,flags=size or 12,flags or''
    local spec=fontTargets[region]
    if not spec then spec={};fontTargets[region]=spec end
    spec.size,spec.flags,spec.fixedSize=size,flags,fixedSize
    region:SetFont(selectedFont(),fixedSize and size or fontSize(size),flags)
end
local function relayoutReadability()
    local f=E.configWindow
    if not f then return end
    local page=f.pages[f.selectedTab]
    if page and page.blocks and #page.blocks>0 then E.ResourceConfigUI.LayoutPage(page)end
    if E.ConfigSearch then E.ConfigSearch.RefreshResults()end
end
function E.RefreshConfigFonts()
    local path=selectedFont()
    for region,spec in pairs(fontTargets)do
        region:SetFont(path,spec.fixedSize and spec.size or fontSize(spec.size),spec.flags)
    end
    for button in pairs(autoButtons)do fitButton(button)end
    local f=E.configWindow
    if f and f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
    if f and f.moduleHint then f.moduleHint:Hide()end
    if E.HideConfigTooltip then E.HideConfigTooltip()end
    relayoutReadability()
    E.RefreshConfigFooter()
end
function E.RefreshConfigContrast()
    controls.RefreshContrast()
    if E.HideConfigTooltip then E.HideConfigTooltip()end
    local f=E.configWindow
    if f and f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
end
function E.RefreshConfigDensity()
    local f=E.configWindow
    if not f then return end
    if f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
    if f.RefreshSidebar then f.RefreshSidebar()end
    if E.LayoutGeneralFocus then E.LayoutGeneralFocus(f.pages[1],f.searchResults and f.searchResults:IsShown())end
    relayoutReadability()
end
function E.RefreshConfigMotion()
    local f=E.configWindow
    if f and f.RefreshReadabilityControls then f.RefreshReadabilityControls()end
    if E.RefreshConfigPreviewMotion then E.RefreshConfigPreviewMotion()end
end
local function trackSearch(parent,widget,label)
    if label then widget.uiLabel=label end
    if not parent.searchGroups then return widget end
    local group=parent.searchCapture
    if not group then
        group=parent.searchOther
        if not group then group={title='Other settings',controls={}};parent.searchOther=group;parent.searchGroups[#parent.searchGroups+1]=group end
    end
    group.controls[#group.controls+1]=widget;return widget
end
local function searchGroup(page,title)
    page.searchGroups=page.searchGroups or{}
    local group={title=title,controls={}};page.searchGroups[#page.searchGroups+1]=group;page.searchCapture=group
end
local function text(parent, value, x, y, size, width)
    local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    t:SetWidth(width or 340)
    t:SetJustifyH("LEFT")
    t:SetJustifyV("TOP")
    font(t, size)
    controls.TextTone(t,'ink')
    t:SetText(value)
    return trackSearch(parent,t,value)
end
local function heading(parent,label,icon,x,y,size)
    local title=text(parent,label,x+(icon and 18 or 0),y,size or 12,686)
    title:SetHeight(18);title:SetJustifyV('MIDDLE');controls.TextTone(title,'accent')
    if icon then
        local art=parent:CreateTexture(nil,'ARTWORK');art:SetSize(13,13)
        art:SetPoint('RIGHT',title,'LEFT',-4,0)
        art:SetTexture('Interface\\Icons\\'..icon);art:SetTexCoord(.08,.92,.08,.92)
        trackSearch(parent,art)
    end
    return title
end
local function divider(parent,anchor,y,inset,alpha)
    local left=parent:CreateTexture(nil,'ARTWORK')
    local right=parent:CreateTexture(nil,'ARTWORK')
    left:SetTexture(WHITE);left:SetHeight(1.5)
    right:SetTexture(WHITE);right:SetHeight(1.5)
    left:SetPoint('LEFT',parent,anchor..'LEFT',inset,y);left:SetPoint('RIGHT',parent,anchor,0,y)
    right:SetPoint('LEFT',parent,anchor,0,y);right:SetPoint('RIGHT',parent,anchor..'RIGHT',-inset,y)
    local r,g,b=.86,.66,.33
    if left.SetGradientAlpha then
        left:SetGradientAlpha('HORIZONTAL',r,g,b,0,r,g,b,alpha)
        right:SetGradientAlpha('HORIZONTAL',r,g,b,alpha,r,g,b,0)
    else
        left:SetVertexColor(r,g,b,alpha*.55);right:SetVertexColor(r,g,b,alpha*.55)
    end
    return left,right
end
local function styleCheckmark(mark)
    mark:SetTexture(TOGGLE_ICON);mark:SetTexCoord(.09,.91,.09,.91)
    mark:SetVertexColor(1,.93,.57,1)
end
local function button(parent, label, width, handler)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetText(label)
    font(b:GetFontString(), 11)
    b:SetHeight(ACTION_HEIGHT)
    if width then b:SetWidth(width)else autoButtons[b]=true;fitButton(b)end
    b:SetScript("OnClick", handler)
    b.uiRole='action'
    return trackSearch(parent,b,label)
end
local actionIcons={
    settings={[[Interface\Icons\INV_Misc_Gear_01]],.06},
    reset={[[Interface\Buttons\UI-RotationLeft-Button-Up]]},
    transfer={[[Interface\Buttons\UI-RotationRight-Button-Up]]},
    left={[[Interface\Buttons\UI-SpellbookIcon-PrevPage-Up]]},
    right={[[Interface\Buttons\UI-SpellbookIcon-NextPage-Up]]},
    up={[[Interface\ChatFrame\UI-ChatIcon-ScrollUp-Up]]},
    down={[[Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up]]},
    remove={[[Interface\Buttons\UI-Panel-MinimizeButton-Up]],.12},
}
local function refreshIconButton(control)
    local disabled=control.iconDisabled
    local shade=disabled and .6 or 1
    control.actionIcon:SetVertexColor(shade,shade,shade,1)
    controls.ThemeColor(control,'SetBackdropBorderColor',{.56,.66,.71,disabled and .55 or 1},
        {.86,.93,.99,disabled and .65 or 1})
end
local function iconButton(parent,label,icon,handler,width,height)
    width,height=width or ACTION_WIDTH,height or ACTION_HEIGHT
    local control=CreateFrame('Button',nil,parent)
    control:SetSize(width,height);controls.StyleField(control)
    local art=control:CreateTexture(nil,'OVERLAY');control.actionIcon=art
    local artSize=math.min(width,height)-6
    local spec=actionIcons[icon]
    local crop=spec[2]or 0
    art:SetTexture(spec[1]);art:SetTexCoord(crop,1-crop,crop,1-crop);art:SetSize(artSize,artSize)
    art:SetPoint('CENTER',control,'CENTER',0,0)
    if art.SetDrawLayer then art:SetDrawLayer('OVERLAY')end
    if control.SetHighlightTexture then
        local hover=control:CreateTexture(nil,'ARTWORK')
        hover:SetTexture(WHITE);hover:SetVertexColor(1,.81,.48,.18)
        hover:SetPoint('TOPLEFT',control,'TOPLEFT',2,-2);hover:SetPoint('BOTTOMRIGHT',control,'BOTTOMRIGHT',-2,2)
        control:SetHighlightTexture(hover)
    end
    local enable,disable=control.Enable,control.Disable
    control.Enable=function(self)enable(self);self.iconDisabled=false;refreshIconButton(self)end
    control.Disable=function(self)disable(self);self.iconDisabled=true;refreshIconButton(self)end
    control:SetScript('OnClick',handler);control.uiRole='action'
    refreshIconButton(control)
    E.ConfigWidgets.tip(control,label)
    return trackSearch(parent,control,label)
end
local function resetButton(parent,label,handler)
    return iconButton(parent,label,'reset',handler)
end
local function typeGlyph(parent,kind,color)
 local g=CreateFrame('Frame',nil,parent);g:SetSize(16,16);g.parts={}
 for i=1,3 do local t=g:CreateTexture(nil,'ARTWORK');g.parts[i]=t end
 g.SetKind=function(self,value,tint)
  self.kind=value
  for i,t in ipairs(self.parts)do
   t:ClearAllPoints();t:SetPoint('CENTER',self,'CENTER',0,value=='segment'and(2-i)*5 or 0)
   t:SetTexture(value=='segment'and[[Interface\AddOns\EpochModsStormscion\Media\Shield\Segment.tga]]or[[Interface\Buttons\WHITE8X8]])
   t:SetSize(value=='segment'and 14 or 16,value=='segment'and 3 or 2)
   t:SetVertexColor(tint and tint[1]or 1,tint and tint[2]or 1,tint and tint[3]or 1,1)
   if value=='segment'or i==1 then t:Show()else t:Hide()end
  end
 end
 g:SetKind(kind,color);return g
end
local function dropdown(parent,label,width,handler)
    local b=CreateFrame('Button',nil,parent);b:SetSize(width,24);b.uiRole='dropdown'
    controls.StyleField(b)
    local hover=b:CreateTexture(nil,'BORDER')
    hover:SetTexture(WHITE);hover:SetVertexColor(.62,.86,1,.13)
    hover:SetPoint('TOPLEFT',b,'TOPLEFT',2,-2);hover:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,2)
    b:SetHighlightTexture(hover)
    local caption=text(b,label or'',8,0,10,width-32);caption:ClearAllPoints()
    caption:SetPoint('TOPLEFT',b,'TOPLEFT',8,0);caption:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-28,0);caption:SetJustifyV('MIDDLE')
    if caption.SetWordWrap then caption:SetWordWrap(false)end
    local arrow=b:CreateTexture(nil,'ARTWORK');arrow:SetTexture('Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up')
    arrow:SetSize(16,16);arrow:SetPoint('RIGHT',b,'RIGHT',-5,0);b.arrow=arrow
    b.GetFontString=function()return caption end
    b.SetText=function(_,value)caption:SetText(value)end
    b.GetText=function()return caption:GetText()end
    b.SetLeadingGlyph=function(self,kind,color)
        if not self.leadingGlyph then self.leadingGlyph=typeGlyph(self,kind,color);self.leadingGlyph:SetPoint('LEFT',self,'LEFT',7,0)end
        self.leadingGlyph:SetKind(kind,color);caption:ClearAllPoints();caption:SetPoint('TOPLEFT',self,'TOPLEFT',28,0);caption:SetPoint('BOTTOMRIGHT',self,'BOTTOMRIGHT',-28,0)
    end
    local enable,disable=b.Enable,b.Disable
    b.Enable=function(self)enable(self);controls.TextTone(caption,'ink');arrow:SetVertexColor(1,1,1,1)end
    b.Disable=function(self)disable(self);controls.TextTone(caption,'muted');arrow:SetVertexColor(1,1,1,.55)end
    b:SetScript('OnClick',handler);return trackSearch(parent,b,label)
end
local choices,choiceCatcher
local popupAnchors=setmetatable({},{__mode='k'})
function E.SetConfigPopupCatcher(popup,dismiss)
 if not popup then
  if choiceCatcher then
   choiceCatcher.popup=nil;choiceCatcher:SetScript('OnMouseDown',nil);choiceCatcher:Hide()
  end
  return
 end
 if not choiceCatcher then
  choiceCatcher=CreateFrame('Frame',nil,UIParent);choiceCatcher:SetAllPoints(UIParent);choiceCatcher:SetFrameStrata('TOOLTIP');choiceCatcher:EnableMouse(true)
 end
 choiceCatcher.popup=popup
 local anchor=popup.anchor
 if anchor and anchor.HookScript and not popupAnchors[anchor]then
  popupAnchors[anchor]=true
  anchor:HookScript('OnHide',function(self)
   local openPopup=choiceCatcher.popup
   if openPopup and openPopup.anchor==self then openPopup:Hide()end
  end)
 end
 if popup.GetFrameLevel and choiceCatcher.SetFrameLevel then choiceCatcher:SetFrameLevel(math.max(0,popup:GetFrameLevel()-1))end
 choiceCatcher:SetScript('OnMouseDown',dismiss);choiceCatcher:Show()
end
local function choiceRow(parent,width)
    local b=CreateFrame('Button',nil,parent);b:SetSize(width,22);b.uiRole='choice'
    local caption=text(b,'',24,0,10,width-30);caption:ClearAllPoints();caption:SetPoint('TOPLEFT',b,'TOPLEFT',24,0);caption:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-6,0);caption:SetJustifyV('MIDDLE')
    if caption.SetWordWrap then caption:SetWordWrap(false)end
    b.GetFontString=function()return caption end
    b.SetText=function(_,value)caption:SetText(value)end
    b.GetText=function()return caption:GetText()end
    b.SetOptionIcon=function(self,option,compact)
        if self.icon then self.icon:Hide()end;if self.glyph then self.glyph:Hide()end
        if option.glyph then
            if not self.glyph then self.glyph=typeGlyph(self,option.glyph,option.color);self.glyph:SetPoint('LEFT',self,'LEFT',24,0)end
            self.glyph:SetKind(option.glyph,option.color);self.glyph:Show()
        elseif option.icon then
            if not self.icon then self.icon=self:CreateTexture(nil,'ARTWORK');self.icon:SetSize(16,16);self.icon:SetPoint('LEFT',self,'LEFT',24,0)end
            self.icon:SetTexture(option.icon);self.icon:SetTexCoord(.08,.92,.08,.92);self.icon:Show()
        end
        local inset=(option.icon or option.glyph)and 46 or (compact and not option.checkbox and not option.checked and 10 or 24)
        caption:ClearAllPoints();caption:SetPoint('TOPLEFT',self,'TOPLEFT',inset,0);caption:SetPoint('BOTTOMRIGHT',self,'BOTTOMRIGHT',-6,0)
    end
    b.mark=b:CreateTexture(nil,'ARTWORK');styleCheckmark(b.mark)
    b.mark:SetSize(14,14);b.mark:SetPoint('LEFT',b,'LEFT',4,0)
    if b.SetHighlightTexture and b.GetHighlightTexture then
        b:SetHighlightTexture('Interface\\Buttons\\WHITE8X8');b:GetHighlightTexture():SetVertexColor(.7,.8,.9,.12)
    end
    return trackSearch(parent,b)
end
local function bounds(frame)
 if not frame.GetLeft or not frame.GetEffectiveScale then return end
 local l,r,t,b=frame:GetLeft(),frame:GetRight(),frame:GetTop(),frame:GetBottom()
 if not l or not r or not t or not b then return end
 local scale=frame:GetEffectiveScale();return l*scale,r*scale,t*scale,b*scale
end
local function popupOwner(anchor)
 local owner=anchor.GetParent and anchor:GetParent()
 while owner do
  if owner.uiPopupBounds then return owner end
  owner=owner.GetParent and owner:GetParent()
 end
 return UIParent
end
function E.PlaceConfigPopup(frame,anchor,width,height)
 local l,r,t,b=bounds(popupOwner(anchor))
 local x,_,at,ab=bounds(anchor)
 frame:ClearAllPoints()
 if not l or not x or not frame.GetEffectiveScale then frame:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',0,-2);return end
 local scale=frame:GetEffectiveScale();local w,h=width*scale,height*scale
 x=math.max(l,math.min(x,r-w));local y=ab-2*scale
 if y-h<b and at+h+2*scale<=t then y=at+h+2*scale end
 y=math.max(b+h,math.min(t,y))
 local sl,_,_,sb=bounds(UIParent)
 frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',(x-(sl or 0))/scale,(y-(sb or 0))/scale)
end
function E.ApplyChoiceMenuScale()E.HideChoiceMenu()end
function E.HideChoiceMenu()
    if choices then choices:Hide();choices.anchor=nil end
    if choiceCatcher and choiceCatcher.popup==choices then E.SetConfigPopupCatcher()end
end
local function trackChoiceHover(menu,elapsed)
    local anchor=menu.anchor
    if not anchor or not anchor:IsVisible()or InCombatLockdown()then E.HideChoiceMenu();return end
    if MouseIsOver(anchor)or MouseIsOver(menu)then menu.outside=0
    else
        menu.outside=menu.outside+elapsed
        if menu.outside>.25 then E.HideChoiceMenu()end
    end
end
function E.ResourceChoiceMenu(anchor,options,current,choose,shortcuts)
    local storm=type(shortcuts)=='table' and shortcuts.stormbar==true
    local minimap=type(shortcuts)=='table'and shortcuts.minimap==true
    local hover=minimap and shortcuts.hover==true
    if choices and choices:IsShown()and choices.anchor==anchor and not(choices.hoverMenu and not hover)then
        E.HideChoiceMenu();return choices
    end
    if E.HideSpellSearch then E.HideSpellSearch()end
    if not choices then
        choices=CreateFrame('Frame','EpochModsResourceChoices',UIParent);choices.buttons={};choices.uiRole='menu'
        choices:SetFrameStrata('TOOLTIP');choices:SetClampedToScreen(true);choices:EnableMouse(true);choices:EnableMouseWheel(true)
        choices:SetScript('OnHide',function(self)
            if self.filter then self.filter:ClearFocus();self.filter:Hide();self.filterChanged=nil end
            self:SetScript('OnUpdate',nil);self.anchor=nil;self.hoverMenu=nil;E.SetConfigPopupCatcher()
        end)
        registerEscape(choices,'EpochModsResourceChoices')
        choices:SetScript('OnMouseWheel',function(_,delta)
            choices.offset=math.max(0,math.min(math.max(0,#choices.options-choices.count),choices.offset-delta*(choices.columns or 1)));choices.refresh()
        end)
        choices.continued=text(choices,'',8,0,9,160);choices.continued:ClearAllPoints();choices.continued:SetPoint('BOTTOMLEFT',choices,'BOTTOMLEFT',8,4)
    end
    if choices.minimapStyle~=minimap or choices.stormStyle~=storm then
        choices.stormStyle=storm
        choices.minimapStyle=minimap
        if minimap and E.CPA and E.CPA.SetBagInsetAppearance then E.CPA.SetBagInsetAppearance(choices)
        elseif E.CPA and E.CPA.SetPanelAppearance then E.CPA.SetPanelAppearance(choices,'popup')
        else
            choices:SetBackdrop({bgFile=WHITE,edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=8,insets={left=2,right=2,top=2,bottom=2}})
            choices:SetBackdropColor(.035,.045,.055,1);choices:SetBackdropBorderColor(.65,.65,.65,1)
        end
        themePanel(choices)
        if storm then controls.ThemeBackdrop(choices,{.032,.043,.062,.93},{.92,.74,.43,.92})end
    end
    local filter=storm and options.filter
    local query=options.query or ''
    if choices.filter then choices.filter:ClearFocus();choices.filter:Hide();choices.filterChanged=nil end
    if filter then options=filter(query)end
    choices.options=options;choices.current=current;choices.choose=choose;choices.offset=0;choices.anchor=anchor
    choices:SetScale(E.GetConfigScale())
    local fontSize,padding=minimap and 12 or 11,minimap and 6 or 4
    if storm then fontSize,padding=12,7 end
    local width=storm and 170 or math.max(120,anchor:GetWidth());for _,option in ipairs(options)do width=math.max(width,#option.label*((minimap or storm) and 7 or 6)+54)end
    local columns=1
    if storm and shortcuts.columns==2 and #options>6 and UIParent:GetWidth()/E.GetConfigScale()>480 then columns=2 end
    choices.columns=columns
    width=math.min(360,width)
    if storm then
        width=math.min(UIParent:GetWidth()/E.GetConfigScale()-20,columns*math.max(filter and 324 or 204,width))
    end
    local inset=filter and 30 or 0
    local limit=storm and math.max(3,math.min(14,math.floor((UIParent:GetHeight()/E.GetConfigScale()-70-inset)/26))) or 10
    local count=math.min(limit*columns,#options);choices.count=count
    if #options==0 then E.HideChoiceMenu();return choices end
    local rowHeight=minimap and 30 or (shortcuts and 26 or 22)
    if shortcuts then width=math.max(minimap and 190 or 180,width)end
    local extra=#options>count and 16 or 0
    for index,option in ipairs(options)do if option.value==current and index>count then choices.offset=math.min(index-1,#options-count);break end end
    local rows=math.ceil(count/columns)
    local height=rows*rowHeight+padding*2+extra+inset
    local cell=(width-padding*2)/columns
    if columns>1 then
        if not choices.split then
            choices.split=choices:CreateTexture(nil,'BORDER')
            choices.split:SetTexture(WHITE);choices.split:SetVertexColor(.72,.59,.36,.32)
        end
        choices.split:ClearAllPoints();choices.split:SetPoint('TOP',choices,'TOP',0,-padding-inset)
        choices.split:SetSize(1,rows*rowHeight);choices.split:Show()
    elseif choices.split then choices.split:Hide() end
    choices:SetSize(width,height);E.PlaceConfigPopup(choices,anchor,width,height)
    if choices.SetFrameLevel and E.configWindow and E.configWindow.GetFrameLevel then choices:SetFrameLevel(E.configWindow:GetFrameLevel()+50)end
    choices.refresh=function()
        if filter then
            count=math.min(limit*columns,#choices.options);choices.count=count
            rows=math.ceil(count/columns);extra=#choices.options>count and 16 or 0
            choices:SetHeight(rows*rowHeight+padding*2+extra+inset)
            if columns>1 then choices.split:SetHeight(rows*rowHeight)end
        end
        if extra>0 then choices.continued:SetText(('%d-%d of %d  •  Scroll'):format(choices.offset+1,choices.offset+count,#choices.options));choices.continued:Show()else choices.continued:Hide()end
        for i=1,count do
            local b=choices.buttons[i];if not b then b=choiceRow(choices,320);choices.buttons[i]=b end
            b:SetSize(cell,rowHeight);b:ClearAllPoints();b:SetPoint('TOPLEFT',choices,'TOPLEFT',padding+((i-1)%columns)*cell,-padding-inset-math.floor((i-1)/columns)*rowHeight)
            local caption=b:GetFontString();if fontTargets[caption]~=fontSize then font(caption,fontSize)end
            local option=choices.options[i+choices.offset];b:SetText(option.label);b:SetOptionIcon(option,minimap and option.value~=choices.current)
            if filter or option.hint or b.configTooltipBound then E.ConfigWidgets.tip(b,function()
                if option.hint then return option.hint end
                if filter then return option.label end
            end)end
            if option.selected and not b.selection then
                local selection=b:CreateTexture(nil,'BACKGROUND');b.selection=selection
                selection:SetTexture(WHITE);selection:SetAllPoints(b);selection:SetVertexColor(1,.75,.32,.22)
            end
            if b.selection then if option.selected then b.selection:Show()else b.selection:Hide()end end
            if option.checkbox and not b.checkbox then
                local box=b:CreateTexture(nil,'BACKGROUND');b.checkbox=box
                box:SetTexture([[Interface\Buttons\UI-CheckBox-Up]]);box:SetTexCoord(.125,.875,.125,.875)
                box:SetSize(18,18);box:SetPoint('LEFT',b,'LEFT',2,0)
            end
            if b.checkbox then if option.checkbox then b.checkbox:Show()else b.checkbox:Hide()end end
            if not option.heading and (option.checked or option.value==choices.current)then b.mark:Show()else b.mark:Hide()end
            if option.separator and not b.separator then
                local line=b:CreateTexture(nil,'ARTWORK');b.separator=line
                line:SetTexture(WHITE);line:SetHeight(1);line:SetVertexColor(.59,.47,.29,.9)
                line:SetPoint('TOPLEFT',b,'TOPLEFT',5,0);line:SetPoint('TOPRIGHT',b,'TOPRIGHT',-5,0)
            end
            if b.separator then if option.separator then b.separator:Show()else b.separator:Hide()end end
            local disabled=option.disabled==true or type(option.disabled)=='function'and option.disabled()
            if option.heading then b:Disable();controls.TextTone(caption,'accent')
            elseif disabled then b:Disable();controls.TextTone(caption,'muted')
            else b:Enable();controls.TextTone(caption,'ink')end
            b:SetScript('OnClick',not option.heading and function()E.HideChoiceMenu();choices.choose(option.value)end or nil);b:Show()
        end
        for i=count+1,#choices.buttons do choices.buttons[i]:Hide()end
    end
    if filter then
        if not choices.filter then
            local box=E.ResourceConfigUI.EditBox(choices,200,24);choices.filter=box
            box:SetPoint('TOPLEFT',choices,'TOPLEFT',7,-6);box:SetMaxLetters(60);box:SetTextInsets(6,22,0,0)
            E.UISearch.Attach(box,{placeholder='Filter widgets',onChange=function(value)
                if choices.filterChanged then choices.filterChanged(value)end
            end,onSubmit=function()
                for _,option in ipairs(choices.options)do
                    if not option.disabled and not option.heading and not option.back then
                        E.HideChoiceMenu();choices.choose(option.value);return
                    end
                end
            end})
            box:SetScript('OnEscapePressed',E.HideChoiceMenu)
        end
        choices.filter:SetWidth(width-14);choices.filter:SetText(query);choices.filter:Show()
        choices.filterChanged=function(value)
            choices.options=filter(value);choices.offset=0;choices.refresh()
        end
    end
    choices.refresh()
    choices.hoverMenu=hover;choices.outside=0
    choices:SetScript('OnUpdate',hover and trackChoiceHover or nil)
    if hover then E.SetConfigPopupCatcher();choices.catcher=nil
    else E.SetConfigPopupCatcher(choices,E.HideChoiceMenu);choices.catcher=choiceCatcher end
    choices:Show()
    if filter then choices.filter:SetFocus();choices.filter:HighlightText()end
    return choices
end
local footerHints={
    [3]='Enemy buffs and debuffs have separate filters, positions, and icon controls.',
    [4]='Preview compact and expanded unit frames, including healing and absorbs.',
    [5]='Set separate rules for aura rows, missing buffs, and active buffs and procs.',
    [6]='Click a preview element or its gear to edit it in the Resources layout.',
    [7]='In One Bag, hover a bag icon to find its slots or hover the coins for session money.',
    [8]='Set camera and weather here. Quest and dialogue shortcuts are in Automation.',
    [9]='Control chat appearance, shortcuts, and history across reloads.',
    [10]='In Arrange frames, click a bar to edit it.',
    [11]='Set incoming healing and shield appearance for unit frames and Resources.',
    [12]='Choose which control effects, casts, and low-resource events to announce.',
    [13]='Set shared timer styles and override them for individual displays.',
    [14]='Preview loot, currency, professions, and skill gains.',
    [15]='Manage consumable macros here. Hold Shift at a merchant to skip vendor automation.',
    [16]='Click a scroll area in Arrange frames to edit its appearance and events.',
    [19]='Trinket Mode shows equipped trinkets. Manage equipment sets, swaps and queues here.',
    [20]='Open Market on the auction house Browse tab. Use the Auctions tab to post and cancel listings.',
    [21]='Assign a key and add actions in the ring editor. Saved layouts can be copied to other characters.',
}
function E.RefreshConfigFooter()
    local f=E.configWindow
    if not f or not f.footerHint then return end
    local page=f.selectedTab
    local hint=footerHints[page]
    local tab=f.pages[page]
    if tab and tab.hasMaster and not E.ModuleEnabled(tab.module)then
        hint=nil
    elseif E.Setup and E.Setup.active then
        hint='Setup draft. Finish saves your changes.'
    elseif page==1 and EpochModsStormscionDB.pendingUIFont then
        hint='Restart WoW to apply this font in game.'
    elseif page and f.footerQueuedPage==page and InCombatLockdown()then
        hint='Changes on this page apply after combat.'
    elseif page==23 and E.GroupFramesLoader then
        hint=E.GroupFramesLoader.Status()
    end
    f.footerHint:SetText(hint or '')
end
function E.RefreshConfigFooterAfterEdit()
    local f=E.configWindow
    if not f then return end
    if InCombatLockdown()then f.footerQueuedPage=f.selectedTab end
    E.RefreshConfigFooter()
end
local function checkButton(parent)
    local b=CreateFrame('CheckButton',nil,parent);b:SetSize(16,16);b.uiRole='checkbox'
    if b.SetHitRectInsets then b:SetHitRectInsets(-3,-3,-3,-3)end
    local up=b:CreateTexture(nil,'BACKGROUND');b.normalArt=up;up:SetTexture([[Interface\Buttons\UI-CheckBox-Up]]);up:SetAllPoints(b);up:SetTexCoord(.125,.875,.125,.875)
    if b.SetNormalTexture then b:SetNormalTexture(up)end
    if b.SetPushedTexture then
        b:SetPushedTexture([[Interface\Buttons\UI-CheckBox-Down]])
        if b.GetPushedTexture then b:GetPushedTexture():SetTexCoord(.125,.875,.125,.875)end
    end
    if b.SetHighlightTexture then
        b:SetHighlightTexture([[Interface\Buttons\UI-CheckBox-Highlight]])
        if b.GetHighlightTexture then b:GetHighlightTexture():SetTexCoord(.125,.875,.125,.875)end
    end
    local face=b:CreateTexture(nil,'BORDER');face:SetTexture(WHITE)
    face:SetPoint('TOPLEFT',b,'TOPLEFT',2,-2);face:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,2)
    face:SetVertexColor(.77,.47,.12,.24);face:Hide()
    -- Keep the native check art, with more of its visible area inside the box.
    local mark=b:CreateTexture(nil,'ARTWORK');styleCheckmark(mark)
    mark:SetAllPoints(b);mark:Hide()
    local nativeSet,nativeGet=b.SetChecked,b.GetChecked
    local function sync(self)
        local value=not not nativeGet(self)
        if value then face:Show();mark:Show()else face:Hide();mark:Hide()end
        return value
    end
    b.SetChecked=function(self,value)nativeSet(self,value);sync(self)end
    b.GetChecked=sync;b.GetCheckedTexture=function()return mark end
    return trackSearch(parent,b)
end
local function editBox(parent,width,height)
    local edit=CreateFrame('EditBox',nil,parent)
    edit:SetSize(width,height);edit:SetAutoFocus(false);font(edit,11)
    controls.StyleEditBox(edit)
    return trackSearch(parent,edit)
end
local sliderThumb=controls.SliderThumb
local function checkbox(parent, label, y, checked, callback)
    local b = checkButton(parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 5, y)
    b.label = text(parent, label, 27, y - 3, 12, 307)
    if b.SetHitRectInsets then b:SetHitRectInsets(-3,-math.min(270,labelWidth(b.label,label)+8),-3,-3)end
    b:SetChecked(checked)
    b:SetScript("OnClick", function(self)
        callback(not not self:GetChecked())
    end)
    if E.ConfigTooltip and E.ConfigWidgets.tip then E.ConfigWidgets.tip(b,E.ConfigTooltip('general',{label=label}))end
    return b
end
E.ConfigWidgets={text=text,heading=heading,divider=divider,button=button,iconButton=iconButton,resetButton=resetButton,dropdown=dropdown,checkbox=checkbox,editBox=editBox,font=font,checkButton=checkButton,sliderThumb=sliderThumb}
local function updateReload()
    local f = E.configWindow
    if not f then return end
    local combat = InCombatLockdown and InCombatLockdown()
    if combat then f.reload:Disable();if f.arrange then f.arrange:Disable()end
    else f.reload:Enable();if f.arrange then f.arrange:Enable()end end
end
local function savePosition(f)
    local point, _, relativePoint, x, y = f:GetPoint(1)
    EpochModsStormscionDB.window = {point=point, relativePoint=relativePoint, x=x, y=y}
end
local function selectTab(index)
    local f = E.configWindow
    if index==2 then index=14 end
    if not f.pages[index]then return end
    E.HideChoiceMenu()
    if E.HideSpellSearch then E.HideSpellSearch()end
    local old=f.pages[f.selectedTab]
    if old and not(f.searchResults and f.searchResults:IsShown())then old.scrollPosition=f.scrollOffset end
    f.selectedTab = index
    if f.RefreshSidebar then f.RefreshSidebar(index)end
    if index>2 and not f.pages[index].built and E.BuildCPAPage then E.BuildCPAPage(f.pages[index],index)end
    for i, page in ipairs(f.pages) do
        local tab=f.tabs[i]
        if i == index then page:Show();tab.selected:Show()
        else page:Hide();if tab then tab:Enable();tab.selected:Hide()end end
    end
    f.content:SetHeight(f.pages[index].contentHeight)
    f.UpdateScrollRange()
    f.ScrollTo(f.pages[index].scrollPosition or 0)
    f.scroll:SetHorizontalScroll(0)
    if f.pages[index].refresh then f.pages[index].refresh()end
    if E.OnConfigTabSelected then E.OnConfigTabSelected(index,f.pages[index])end
    E.RefreshConfigFooter()
end
E.SelectConfigTab=selectTab
-- Numeric indices remain as compatibility anchors for saved routes and old callers.
local sidebarGroups={
    {'Setup & Profiles',{{1,'general','General','Set up Storm UI and manage profiles.'}}},
    {'Combat & HUD',{
        {25,'actionBars','Action Bars','Arrange action bars and set their behavior.','action bar key bindings'},
        {5,'auras','Player Auras','Customize your buff, debuff, and enchant rows.','buffs debuffs'},
        {13,'cooldowns','CD Tracking','Set countdown text, swipes, and expiry cues.','cooldowns timers & icons cooldown timer'},
        {18,'auraTrackers','Spell Tracking','Configure spell icons, bar colors, and health triggers.','spell effects aura trackers buff debuff procs tints execute'},
        {6,'resources','Resources','Build a HUD for health, power, shields, and timers.'},
        {17,'horizontalBars','Cast & Swing','Choose where cast bars and swing timers appear.','cast bars swing timers'},
        {21,'rings','Radial Rings','Open spells, items, and gear sets in radial menus.'},
        {12,'alerts','Alerts','Show urgent alerts and announce important casts.'},
        {16,'combatText','Combat Text','Show damage, healing, and combat events as floating text.'},
        {28,'combatMeter','Combat Meter','Compare damage and healing across pulls and sessions.','damage meter dps hps healing encounters instances sessions'},
    }},
    {'Maps & Quests',{
        {29,'nearby','Nearby','Spot hostile players, rares and specific quest targets nearby.','spy stealth watch list enemies rare alerts'},
        {22,'questing','Questing','Find quest starters, objectives, and turn-ins on the map.'},
        {26,'minimapControls','Minimap','Arrange minimap buttons and customize map markers.'},
        {24,'dungeonLoot','Dungeon Loot','Browse and search boss drops from the dungeon map.'},
    }},
    {'Frames & Healing',{
        {4,'playerframe','Unit Frames','Style the player, target, focus, and related frames.'},
        {23,'groupFrames','Group Frames','Arrange party and raid frames and their indicators.','party raid frames'},
        {3,'nameplates','Nameplates','Style unit plates and control their aura icons.'},
        {11,'healing','Healing & Absorbs','Show incoming heals and shields on frames and the HUD.'},
    }},
    {'Inventory & Gear',{
        {7,'bags','Bags','Customize inventory windows, search, and item markers.'},
        {19,'itemrack','Gear Rack','Manage equipment sets and show equipped trinkets.'},
        {20,'auctions','Auction House','Customize the auction window and its controls.'},
        {14,'displays','Loot & Progress','Show loot, experience, and progress notifications.'},
    }},
    {'Interface & Tools',{
        {10,'interface','Interface','Customize Blizzard windows, widgets, and interface details.'},
        {30,'stormbar','StormBar','Dock information and shortcuts on the edges of your screen.','titan panel data bar gold fps latency widgets'},
        {8,'gameplay','Gameplay','Set quest, NPC, camera, and other gameplay conveniences.'},
        {15,'automation','Automation','Set up repairs, junk selling, sorting, and restocking.'},
        {9,'chat','Chat','Customize chat colors, history, input, and layout.'},
        {27,'tooltips','Tooltips','Choose where tooltips appear and what they show.'},
    }},
}
local routes,byID,ordered,routeCount={},{},{},0
for _,group in ipairs(sidebarGroups)do
    for _,route in ipairs(group[2])do
        local index,id,title,description,aliases=unpack(route)
        local entry={index=index,module=id,title=title,category=group[1],description=description,aliases=aliases}
        routes[index]=entry;byID[id]=entry;ordered[#ordered+1]=entry
        routeCount=math.max(routeCount,index)
    end
end
E.ConfigNavigation=routes
E.ConfigNavigationOrder=ordered
function E.GetConfigDestination(id)return byID[id]end
function E.SelectConfigPage(id)
    local route=byID[id]
    if not route or not E.configWindow then return false end
    selectTab(route.index)
    return true
end
local function destinationSchema(module)
    return E.CPA and E.CPA.schemas and E.CPA.schemas[module]
end
local function hasModuleMaster(schema)
    return schema and not (schema.noMaster or schema.planned)
end
function E.ConfigHasModuleToggle(module)
    return not not hasModuleMaster(destinationSchema(module))
end
function E.ConfigModuleStatus(module)
    if module=='general'then return end
    local schema=destinationSchema(module)
    if not schema or schema.planned then return 'Unavailable' end
    if not hasModuleMaster(schema)then return end
    return E.Settings(module) and E.ModuleEnabled(module)and'Enabled'or'Off'
end
local moduleIcon=[[Interface\Icons\INV_Misc_Gear_01]]
function E.PaintConfigModuleIcon(icon,status)
    if status~='Enabled'and status~='Off'then icon:Hide();return end
    icon:SetTexture(moduleIcon)
    icon:SetTexCoord(.08,.92,.08,.92)
    local on=status=='Enabled'
    if icon.SetDesaturated then icon:SetDesaturated(not on)end
    icon:SetVertexColor(on and 1 or .66,on and .95 or .67,on and .80 or .68,1)
    icon:Show()
end
local setAllModulesEnabled
local function showModuleHint(window,tab,description)
    local hint=window.moduleHint
    if not hint then
        hint=CreateFrame('Frame',nil,window);window.moduleHint=hint
        hint:SetFrameStrata('TOOLTIP');hint:SetClampedToScreen(true);hint:SetWidth(246)
        setHelpBackdrop(hint)
        local label=hint:CreateFontString(nil,'ARTWORK');hint.label=label
        label:SetPoint('TOPLEFT',hint,'TOPLEFT',10,-7);label:SetWidth(226);label:SetJustifyH('LEFT')
        font(label,11)
        controls.TextTone(label,'ink',HELP_TEXT)
    end
    if E.HideConfigTooltip then E.HideConfigTooltip()end
    hint.owner=tab;hint.label:SetText(description)
    local height=hint.label.GetStringHeight and hint.label:GetStringHeight()or 22
    hint:SetHeight(math.max(28,height+14))
    hint:ClearAllPoints();hint:SetPoint('LEFT',tab,'RIGHT',6,0);hint:Show()
end
local function hideModuleHint(window,tab)
    local hint=window.moduleHint
    if hint and (not tab or hint.owner==tab)then hint.owner=nil;hint:Hide()end
end
local function build()
    local f = CreateFrame("Frame", "EpochModsStormscionConfig", UIParent)
    E.configWindow = f
    f:SetSize(WINDOW_WIDTH, 690);f.uiPopupBounds=true
    f:SetScale(E.GetConfigScale())
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if E.CPA and E.CPA.SetPanelAppearance then E.CPA.SetPanelAppearance(f,'window',1);themePanel(f)
    else controls.StyleField(f)end
    local w = EpochModsStormscionDB.window or {}
    local valid = {CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,
        TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
    f:SetPoint(valid[w.point] and w.point or "CENTER", UIParent,
        valid[w.relativePoint] and w.relativePoint or "CENTER",
        tonumber(w.x) or 0, tonumber(w.y) or 0)
    local function stopMoving(self)
        if not self.movingConfig then return end
        self:StopMovingOrSizing();self.movingConfig=nil
        savePosition(self)
        if self.pendingScale then self.pendingScale=nil;E.ApplyConfigScale()end
    end
    f:SetScript('OnDragStart',function(self)self.movingConfig=true;self:StartMoving()end)
    f:SetScript('OnDragStop',stopMoving)
    f:SetScript('OnHide',function(self)
        if self.UnregisterEvent then self:UnregisterEvent('MODIFIER_STATE_CHANGED')end
        stopMoving(self);hideModuleHint(self);E.HideChoiceMenu();if E.HideSpellSearch then E.HideSpellSearch()end
    end)
    text(f, "Storm UI", 18, -13, 18, 170)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -3)
    close:SetScript("OnClick", function() f:Hide() end)
    f.close = close
    f.tabs, f.pages = {}, {}
    local nav=CreateFrame('ScrollFrame',nil,f);f.sidebar=nav;nav:SetPoint('TOPLEFT',f,'TOPLEFT',15,-49);nav:SetSize(145,590)
    local menu=CreateFrame('Frame',nil,nav);menu:SetSize(145,590);nav:SetScrollChild(menu)
    local enableAll=button(f,'Enable all',67,function()setAllModulesEnabled(true)end)
    local disableAll=button(f,'Disable all',72,function()setAllModulesEnabled(false)end)
    enableAll:SetPoint('TOPLEFT',nav,'BOTTOMLEFT',2,-7)
    disableAll:SetPoint('LEFT',enableAll,'RIGHT',3,0)
    font(enableAll:GetFontString(),10);font(disableAll:GetFontString(),10)
    E.ConfigWidgets.tip(enableAll,'Enable every module with a master switch in this profile.')
    E.ConfigWidgets.tip(disableAll,'Disable every module with a master switch in this profile.')
    local function sectionHeader(title)
        local header=CreateFrame('Frame',nil,menu);header:SetSize(145,23)
        heading(header,title,nil,7,-3,10):SetWidth(130)
        divider(header,'TOP',-18,4,.64)
        return header
    end
    local headers={}
    for groupIndex,group in ipairs(sidebarGroups)do
        headers[groupIndex]=sectionHeader(group[1])
        for _,spec in ipairs(group[2])do
            local index=spec[1]
            local route=routes[index]
            local tab=CreateFrame('Button',nil,menu)
            tab:SetSize(132,27)
            tab:SetScript('OnClick',function()
                local search=E.ConfigSearch
                if f.selectedTab~=index or search and search.query~='' then
                    selectTab(index)
                    if search then search.VisitModule(route)end
                end
            end)
            tab.background=tab:CreateTexture(nil,'BACKGROUND')
            tab.background:SetAllPoints(tab);tab.background:SetTexture(WHITE)
            local label=text(tab,route.title,23,0,11,104)
            label:SetHeight(27);label:SetJustifyV('MIDDLE')
            if label.SetWordWrap then label:SetWordWrap(false)end
            if tab.SetFontString then tab:SetFontString(label)end
            tab:SetText(route.title);tab.label=label
            if tab.SetHighlightTexture and tab.GetHighlightTexture then
                tab:SetHighlightTexture(WHITE);tab:GetHighlightTexture():SetVertexColor(.70,.82,.96,.12)
            end
            local selected=tab:CreateTexture(nil,'OVERLAY');selected:SetPoint('TOPLEFT',tab,'TOPLEFT',3,-3);selected:SetSize(2,21)
            selected:SetTexture(WHITE);selected:SetVertexColor(.94,.78,.43,1);selected:Hide();tab.selected=selected
            tab.statusMark=tab:CreateTexture(nil,'OVERLAY');tab.statusMark:SetPoint('LEFT',tab,'LEFT',8,0)
            tab.statusMark:SetSize(11,11);tab.statusMark:Hide()
            tab:SetScript('OnEnter',function(self)showModuleHint(f,self,route.description)end)
            tab:SetScript('OnLeave',function(self)hideModuleHint(f,self)end)
            tab:SetScript('OnHide',function(self)hideModuleHint(f,self)end)
            f.tabs[index]=tab
        end
    end
    local disabledHeader=sectionHeader('Disabled')
    local function layoutSidebar()
        hideModuleHint(f)
        local compact=compactView()
        local tabHeight,groupGap=compact and 24 or 29,compact and 3 or 6
        local y=0
        local function place(widget,x,height)
            widget:ClearAllPoints()
            widget:SetPoint('TOPLEFT',menu,'TOPLEFT',x,y)
            y=y-height
        end
        local function placeTab(tab)
            tab:SetHeight(tabHeight-2);tab.label:SetHeight(tabHeight-2);tab.selected:SetHeight(tabHeight-8)
            place(tab,3,tabHeight)
        end
        for i,group in ipairs(sidebarGroups)do
            local header,hasRows=headers[i],false
            for _,spec in ipairs(group[2])do
                local tab=f.tabs[spec[1]]
                if tab.destinationStatus~='Off'then
                    if not hasRows then place(header,0,23);hasRows=true end
                    placeTab(tab)
                end
            end
            if hasRows then header:Show();y=y-groupGap else header:Hide()end
        end
        local hasDisabled=false
        for _,route in ipairs(ordered)do
            local tab=f.tabs[route.index]
            if tab.destinationStatus=='Off'then
                if not hasDisabled then place(disabledHeader,0,23);hasDisabled=true end
                placeTab(tab)
            end
        end
        if hasDisabled then disabledHeader:Show();y=y-groupGap else disabledHeader:Hide()end
        menu:SetHeight(math.max(-y,nav:GetHeight()))
    end
    local function scrollSidebar(offset)
        hideModuleHint(f)
        nav:SetVerticalScroll(math.max(0,math.min(menu:GetHeight()-nav:GetHeight(),offset)))
    end
    local laidOut,lastCompact
    function f.RefreshSidebar(index)
        local current=index or f.selectedTab
        local compact=compactView()
        local layoutChanged=not laidOut or lastCompact~=compact
        local hasEnabled,hasDisabled=false,false
        if E.ConditionalColors then
            hasEnabled=E.ModuleEnabled('conditionalColors')
            hasDisabled=not hasEnabled
        end
        for tabIndex,tab in pairs(f.tabs)do
            local status=E.ConfigModuleStatus(routes[tabIndex].module)
            local selected=tabIndex==current
            if status=='Off'then hasDisabled=true elseif status=='Enabled'then hasEnabled=true end
            if (status=='Off')~=(tab.destinationStatus=='Off')then layoutChanged=true end
            if status~=tab.destinationStatus or selected~=tab.isSelected then
                tab.destinationStatus,tab.isSelected=status,selected
                E.PaintConfigModuleIcon(tab.statusMark,status)
                if selected then
                    controls.ThemeColor(tab.background,'SetVertexColor',{.38,.29,.13,.94},{.27,.20,.07,1})
                    controls.TextTone(tab.label,'accent',{1,.90,.64})
                elseif status=='Off' then
                    controls.ThemeColor(tab.background,'SetVertexColor',{.23,.23,.24,.72},{.09,.10,.12,1})
                    controls.TextTone(tab.label,'muted')
                else
                    controls.ThemeColor(tab.background,'SetVertexColor',{.10,.14,.17,.72},{.025,.04,.06,1})
                    controls.TextTone(tab.label,'ink')
                end
            end
        end
        if layoutChanged then layoutSidebar();laidOut=true;lastCompact=compact end
        if hasDisabled then enableAll:Enable()else enableAll:Disable()end
        if hasEnabled then disableAll:Enable()else disableAll:Disable()end
        local tab=f.tabs[index or layoutChanged and current]
        if nav.GetVerticalScroll and (tab or layoutChanged)then
            local scroll=nav:GetVerticalScroll()or 0
            if tab then
                local _,_,_,_,offset=tab:GetPoint()
                local top=math.max(0,-(offset or 0))
                local bottom=top+tab:GetHeight()
                if top<scroll then scroll=top
                elseif bottom>scroll+nav:GetHeight()then scroll=bottom-nav:GetHeight()end
            end
            scrollSidebar(scroll)
        end
    end
    nav:EnableMouseWheel(true);nav:SetScript('OnMouseWheel',function(_,delta)
        scrollSidebar((nav:GetVerticalScroll()or 0)-30*delta)
    end)
    f.scroll = CreateFrame("ScrollFrame", "EpochModsStormscionConfigScroll", f)
    f.scroll:ClearAllPoints()
    f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 174, -50)
    -- Original-client scroll templates can retain inherited constraints. Give
    -- the viewport real dimensions matching its child, not deferred anchors.
    f.scroll:SetSize(720,590)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(720, 526)
    f.scroll:SetScrollChild(f.content)
    f.scrollBar=CreateFrame('Slider',nil,f);controls.Scrollbar(f.scrollBar,14,562)
    f.scrollBar:SetPoint('TOPLEFT',f.scroll,'TOPRIGHT',8,-14)
    f.scrollBar:SetMinMaxValues(0,0);f.scrollBar:SetValueStep(20)
    local syncing=false
    local function scrollTo(value)
        value=math.max(0,math.min(f.scrollRange or 0,tonumber(value)or 0))
        f.scrollOffset=value;f.scroll:SetVerticalScroll(value);f.scroll:SetHorizontalScroll(0)
        if f.searchResults and f.searchResults.items then E.ConfigSearch.PaintVisible(value)end
        if not syncing then syncing=true;f.scrollBar:SetValue(value);syncing=false end
    end
    f.ScrollTo=scrollTo
    f.UpdateScrollRange=function()
        f.scrollRange=math.max(0,f.content:GetHeight()-f.scroll:GetHeight())
        syncing=true;f.scrollBar:SetMinMaxValues(0,f.scrollRange);syncing=false
        scrollTo(f.scrollOffset or 0)
        if f.scrollRange>0 then f.scrollBar:Show()else f.scrollBar:Hide()end
    end
    f.scrollBar:SetScript('OnValueChanged',function(_,value)if not syncing then scrollTo(value)end end)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript('OnMouseWheel',function(_,delta)E.HideChoiceMenu();if E.HideSpellSearch then E.HideSpellSearch()end;scrollTo((f.scrollOffset or 0)-delta*40)end)
    f.scroll:SetScript('OnScrollRangeChanged',function()f.UpdateScrollRange()end)

    for index=1,routeCount do
        local p = CreateFrame("Frame", nil, f.content)
        p:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, 0)
        p:SetWidth(720)
        p.contentHeight = 526
        p:SetHeight(p.contentHeight)
        f.pages[index] = p
    end
    local general = f.pages[1]
    local function generalSample(y)
        if not E.CreateConfigSample then return end
        local group=general.searchCapture.title
        local sample=E.CreateConfigSample(general,704,84)
        sample:SetPoint('TOPLEFT',general,'TOPLEFT',8,y)
        general.generalSamples=general.generalSamples or{}
        general.generalSamples[group]=sample
        trackSearch(general,sample)
        E.RefreshGeneralSample(general,group)
    end
    searchGroup(general,'Profiles')
    if E.BuildProfileControls then E.BuildProfileControls(general)
    else text(general, 'Interface and module settings', 0, -4, 13)end
    generalSample(-136)
    searchGroup(general,'Window and minimap')
    local center = button(general, "Center window", nil, function()
        f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 0); savePosition(f)
    end)
    center:SetPoint("TOPLEFT", general, "TOPLEFT", 290, -230)
    general.center = center
    general.minimap = checkbox(general, 'Show minimap button', -234,
        not (EpochModsStormscionDB.minimap and EpochModsStormscionDB.minimap.hide), function(value)
            if E.SetMinimapShown then E.SetMinimapShown(value)
            else
                EpochModsStormscionDB.minimap=EpochModsStormscionDB.minimap or {}
                EpochModsStormscionDB.minimap.hide=not value
            end
        end)
    general.minimap:ClearAllPoints();general.minimap:SetPoint('TOPLEFT',general,'TOPLEFT',8,-234)
    general.minimap.label:ClearAllPoints();general.minimap.label:SetPoint('TOPLEFT',general,'TOPLEFT',32,-234)
    general.minimap.label:SetSize(250,16);general.minimap.label:SetJustifyV('MIDDLE')
    local shortcut=text(general,'Type /sui to open Storm UI settings.',8,-263,11,420)
    controls.TextTone(shortcut,'muted')
    searchGroup(general,'Readability')
    general.searchCapture.searchText='Accessibility typography interface font configuration panel window scale text size'
    general.searchCapture.previousFavorites={'general/General/Interface font','general/General/Configuration scale'}
    if E.fontChoices then
        text(general,'Interface font',8,-298,11,112)
        local options={};for _,choice in ipairs(E.fontChoices)do options[#options+1]={value=choice.id,label=choice.label}end
        general.fontChoice=dropdown(general,'',340,function(self)
            E.ResourceChoiceMenu(self,options,E.GetConfigFont().id,E.SetUIFont)
        end)
        general.fontChoice.options=options;general.fontChoice:SetPoint('TOPLEFT',general,'TOPLEFT',124,-292)
        E.ConfigWidgets.tip(general.fontChoice,'The font changes in settings now and in the rest of the game after you restart WoW.')
        general.fontStatus=text(general,'',478,-289,11,224);general.fontStatus:SetHeight(32);general.fontStatus:SetJustifyV('MIDDLE')
        controls.TextTone(general.fontStatus,'muted')
    end
    if E.configTextScaleChoices then
        text(general,'Text size',8,-334,11,112)
        general.textScale=dropdown(general,'',118,function(self)
            E.ResourceChoiceMenu(self,E.configTextScaleChoices,E.GetConfigTextScalePercent(),E.SetConfigTextScalePercent)
        end)
        general.textScale:SetPoint('TOPLEFT',general,'TOPLEFT',124,-328)
        E.ConfigWidgets.tip(general.textScale,'Change the text size in Storm UI settings.')
        local function readabilityCheck(caption,x,get,set,help)
            local box=checkbox(general,caption,-366,get(),set)
            box:ClearAllPoints();box:SetPoint('TOPLEFT',general,'TOPLEFT',x,-366)
            box.label:ClearAllPoints();box.label:SetPoint('TOPLEFT',general,'TOPLEFT',x+24,-366)
            box.label:SetSize(190,18);box.label:SetJustifyV('MIDDLE')
            if box.SetHitRectInsets then box:SetHitRectInsets(-3,-198,-4,-4)end
            E.ConfigWidgets.tip(box,help)
            return box
        end
        general.higherContrast=readabilityCheck('Higher contrast',8,E.HigherContrast,E.SetHigherContrast,
            'Brighten settings text and control outlines against darker backgrounds.')
        general.reducedMotion=readabilityCheck('Reduced motion',228,E.ReducedMotion,E.SetReducedMotion,
            'Reduce animations in Storm UI, including animated settings previews.')
        general.compactView=readabilityCheck('Compact view',448,E.ConfigCompact,E.SetConfigCompact,
            'Tighten spacing in settings and keep all available controls and values visible.')
    end
    f.RefreshReadabilityControls=function()
        if general.fontChoice then
            local current,selected=E.GetUIFont(),E.GetConfigFont()
            general.fontChoice:SetText(selected.label)
            general.fontStatus:SetText(selected~=current and ('In game until restart: '..current.label) or '')
        end
        if general.textScale then
            general.textScale:SetText(E.GetConfigTextScalePercent()..'%')
            general.higherContrast:SetChecked(E.HigherContrast())
            general.reducedMotion:SetChecked(E.ReducedMotion())
            general.compactView:SetChecked(E.ConfigCompact())
        end
        if E.RefreshGeneralSample then E.RefreshGeneralSample(general,'Readability')end
    end
    heading(general,'Panel scale (%)',nil,8,-397)
    local scaleSlider=controls.Slider(general,nil,10,20);general.configScale=scaleSlider
    scaleSlider:SetSize(298,20);scaleSlider:SetPoint('TOPLEFT',general,'TOPLEFT',8,-421)
    scaleSlider:SetMinMaxValues(SCALE_MIN,SCALE_MAX);scaleSlider:SetValueStep(1)
    trackSearch(general,scaleSlider,'Config UI scale (%)')
    local scaleEdit=editBox(general,64,26);general.configScaleEdit=scaleEdit;scaleEdit:SetPoint('TOPLEFT',general,'TOPLEFT',318,-418)
    E.ConfigWidgets.tip(scaleSlider,'Drag from 50% to 100%, then release to resize Storm UI configuration windows.')
    E.ConfigWidgets.tip(scaleEdit,'Enter a configuration-window scale from 50% to 100%, then press Enter.')
    local trackingScale
    local function showScale(value)
        scaleEdit:SetText(tostring(value))
        controls.ClearNumericError(scaleEdit)
    end
    local function refreshScale()
        if trackingScale then return end
        local value=E.GetConfigScalePercent();scaleSlider:SetValue(value);showScale(value)
    end
    f.RefreshScaleControls=refreshScale
    -- Resizing the slider while WoW is tracking the cursor changes the value under it.
    scaleSlider:SetScript('OnValueChanged',function(_,value)showScale(clampScalePercent(value))end)
    controls.BindSliderRelease(scaleSlider,function()trackingScale=true end,function(slider,apply)
        trackingScale=nil
        if apply then E.SetConfigScalePercent(slider:GetValue())else refreshScale()end
    end)
    controls.BindNumber(scaleEdit,function(value)
        if not E.SetConfigScalePercent(value)then refreshScale()end
    end,refreshScale)
    local resetScale=resetButton(general,'Reset the configuration window scale to 67%.',function()E.SetConfigScalePercent(SCALE_DEFAULT)end)
    resetScale:SetPoint('LEFT',scaleEdit,'RIGHT',6,0)
    refreshScale()
    generalSample(-455)
    f.RefreshReadabilityControls()
    searchGroup(general,'Diagnostics')
    general.searchCapture.searchText='Performance CPU memory sampling simulator test tools'
    general.diagnostics=button(general,'Open diagnostics',nil,function()if E.OpenDiagnostics then E.OpenDiagnostics()end end)
    general.diagnostics:SetPoint('TOPLEFT',general,'TOPLEFT',8,-552)
    E.ConfigWidgets.tip(general.diagnostics,'Opens preview simulators, test controls and optional performance sampling. Diagnostics remain off until explicitly enabled.')
    local help=text(general,'Test previews and measure memory and CPU usage. Closing Diagnostics stops all tests.',8,-588,11,680)
    controls.TextTone(help,'muted')
    general.searchCapture=nil
    f.footerHint=text(f,'',0,0,11,f.scroll:GetWidth()-130)
    f.footerHint:ClearAllPoints();f.footerHint:SetPoint('BOTTOMLEFT',f.scroll,'BOTTOMLEFT',6,-35)
    f.footerHint:SetHeight(17);f.footerHint:SetJustifyV('MIDDLE');controls.TextTone(f.footerHint,'muted')
    f.footerVersion=text(f,E.version and('v'..E.version)or'',0,0,10,140)
    f.footerVersion:ClearAllPoints();f.footerVersion:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-18,15)
    f.footerVersion:SetHeight(15);f.footerVersion:SetJustifyH('RIGHT');f.footerVersion:SetJustifyV('MIDDLE')
    controls.TextTone(f.footerVersion,'muted')
    f.reload = button(f, "Reload UI", nil, function()
        if E.Profiles and E.Profiles.draft then E.Print('Finish or cancel setup before reloading.');return end
        -- Always check at the actual click as well as updating the disabled UI.
        if InCombatLockdown and InCombatLockdown() then
            E.Print("Reload UI is available after combat."); return
        end
        ReloadUI()
    end)
    f.reload:SetPoint("TOPRIGHT", f, "TOPRIGHT", -48, -12)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent('UI_SCALE_CHANGED');f:RegisterEvent('DISPLAY_SIZE_CHANGED')
    f:SetScript("OnEvent", function(_,event)
        if event=='MODIFIER_STATE_CHANGED'then
            if E.RefreshTooltipConfigSample then E.RefreshTooltipConfigSample(f.pages[f.selectedTab])end
            return
        end
        updateReload()
        if event=='PLAYER_REGEN_ENABLED'then f.footerQueuedPage=nil end
        E.RefreshConfigFooter()
        if event=='DISPLAY_SIZE_CHANGED'or event=='UI_SCALE_CHANGED'then
            E.ApplyConfigScale()
            local page=f.pages[f.selectedTab];if page and page.refresh then page.refresh()end
        end
    end)
    f:SetScript("OnShow", function()f:RegisterEvent('MODIFIER_STATE_CHANGED');updateReload();E.ApplyConfigScale()end)
    f.SelectTab=selectTab
    registerEscape(f,'EpochModsStormscionConfig')
    selectTab(1)
    updateReload()
    return f
end
function E.OpenConfig()
    EpochModsStormscionDB = EpochModsStormscionDB or {}
    local f = E.configWindow or build()
    f:Show()
    f.RefreshSidebar(f.selectedTab)
    updateReload()
    local page=f.pages[f.selectedTab];if page and page.refresh then page.refresh()end
    E.RefreshConfigFooter()
end

-- Schema-driven CPA pages, built only when their tab is first opened.
local C=E.CPA or {}
local exports={nameplates='Nameplates',playerframe='PlayerFrame',auras='PlayerAuras',resources='Resources',bags='Bags',interface='Interface',healing='NativeHealPrediction',alerts='Alerts',cooldowns='Cooldowns',displays='TextDisplays'}
local fieldSerial=0
local function object(module)return(C.modules and C.modules[module])or E[exports[module]]end
local localPreviews={}
function E.IsModulePreviewActive(module)
    local previews=E.Diagnostics and E.Diagnostics.previews or localPreviews
    return previews[module]~=nil and previews[module]~=false
end
function E.SetModulePreview(module,value)
    local owner=object(module);if not owner or not owner.Preview then return false,'Preview is unavailable.'end
    if value and InCombatLockdown()then return false,'Start previews outside combat.'end
    if value and module~='healing'and not E.ModuleEnabled(module)then return false,'Enable the module to preview it.'end
    if E.Diagnostics then return E.Diagnostics.Preview(module,not not value)end
    local ok,result
    if not value and owner.StopPreview then ok,result=pcall(owner.StopPreview)
    else ok,result=pcall(owner.Preview,not not value)end
    if not ok then return false,tostring(result)end
    if value and result==false then return false,'Enable the module to preview it.'end
    localPreviews[module]=value and true or nil
    return true
end
function E.RefreshModulePreviewControls()
    local f=E.configWindow;if not f then return end
    for _,page in ipairs(f.pages)do if page.preview and page.preview.refresh then page.preview.refresh()end end
end
local function previewAction(a)
    local method=a.method or a.action
    return method=='Preview'or method=='PreviewNativeHealPrediction'or(a.type=='action'and type(a.label)=='string'and a.label:lower():find('preview',1,true)==1)
end
local function get(module,key,fallback)
    local rack=E.GearRack or E.ItemRackIntegration
    if module=='itemrack'and rack then
        local value=rack.GetOption(key);if value~=nil then return value end
    end
    if module=='resources'and E.Resources and E.Resources.Get then
        local v=E.Resources.Get(key);if v~=nil then return v end
    end
    if C.Get then return C.Get(module,key,fallback)end
    return fallback
end
local function refreshEditedConfig()
    local f=E.configWindow
    if not f then return end
    if f.RefreshSidebar then f.RefreshSidebar(f.selectedTab)end
    E.RefreshConfigFooterAfterEdit()
    local page=f.pages[f.selectedTab];if page and page.refresh then page.refresh()end
end
local function changed(module,key,value,bulk)
    local owner=module=='interface' and E.Interface and E.Interface.SettingsOwner and E.Interface.SettingsOwner(key)or module
    local rack=E.GearRack or E.ItemRackIntegration
    if owner=='actionBars'and E.Interface and E.Interface.EnableActionBarForEdit then E.Interface.EnableActionBarForEdit(key)end
    if module=='resources'and E.Resources and E.Resources.Set then E.Resources.Set(key,value,true)
    elseif module=='alerts'and E.Alerts and E.Alerts.Set then E.Alerts.Set(key,value)
    elseif module=='itemrack'and rack and (key=='trinketScale'or key=='swapScale'or key:find('^native%.'))then
        local ok,message=rack.SetOption(key,value);if not ok and message then E.Print(message)end
    elseif C.Set then C.Set(module,key,value)else E.Settings(module)[key]=value end
    local meter=owner=='combatMeter'and E.CombatMeterLoader
    local visuals=C.modules and C.modules[owner]
    if meter and key=='enabled'and value==false then C.ApplyNow(owner)
    elseif C.RequestApply and not(visuals and visuals.ApplyVisualSetting and visuals.ApplyVisualSetting(key))then C.RequestApply(owner)end
    if not bulk then refreshEditedConfig()end
    if owner=='actionBars'and E.Interface and E.Interface.RefreshActionBarEditor then E.Interface.RefreshActionBarEditor()end
    if not bulk and module=='resources'and E.RefreshResourceDetails then E.RefreshResourceDetails()end
end
local function setToggle(module,field,value)
    if field.beforeChange then field.beforeChange()end
    changed(field.module or module,field.key,value)
end
setAllModulesEnabled=function(enabled)
    local prior=enabled and 'Off'or 'Enabled'
    for _,route in ipairs(ordered)do
        if E.ConfigModuleStatus(route.module)==prior then changed(route.module,'enabled',enabled,true)end
    end
    if E.ConditionalColors and E.ModuleEnabled('conditionalColors')~=enabled then
        changed('conditionalColors','enabled',enabled,true)
    end
    refreshEditedConfig()
    if E.ConfigSearch and E.ConfigSearch.RefreshResults then E.ConfigSearch.RefreshResults()end
end
local configTooltip,tooltipOwner
function E.HideConfigTooltip(frame)
    if not tooltipOwner then return end
    local owner=tooltipOwner
    while owner and frame and owner~=frame do owner=owner:GetParent()end
    if not frame or owner then
        tooltipOwner=nil;configTooltip:Hide()
    end
end
local function showConfigTooltip(owner)
    local label,spellID=owner.tooltipText
    if owner.configTooltipContent then label,spellID=owner.configTooltipContent(owner)end
    if owner.uiNumericError then label,spellID=owner.uiNumericError,nil end
    if not label and not spellID then return end
    if not configTooltip then
        configTooltip=CreateFrame('GameTooltip','StormUIConfigTooltip',UIParent,'GameTooltipTemplate')
        configTooltip:SetFrameStrata('TOOLTIP');configTooltip:SetClampedToScreen(true)
        if configTooltip.GetBackdrop then configTooltip.nativeBackdrop=configTooltip:GetBackdrop()end
        if configTooltip.GetBackdropColor then configTooltip.nativeBackground={configTooltip:GetBackdropColor()}end
        if configTooltip.GetBackdropBorderColor then configTooltip.nativeBorder={configTooltip:GetBackdropBorderColor()}end
        configTooltip:Hide()
    end
    local tooltip=configTooltip
    tooltip:Hide()
    -- Use the native map tooltip anchor before SetText or SetHyperlink can show it.
    tooltip:SetOwner(owner,'ANCHOR_CURSOR_RIGHT',5,2)
    tooltip:SetFrameLevel(owner:GetFrameLevel()+5)
    tooltipOwner=owner
    local line=StormUIConfigTooltipTextLeft1
    if line and line.GetFont and not tooltip.nativeHelpFont then
        local path,size,flags=line:GetFont()
        if path and size then tooltip.nativeHelpFont={path,size,flags}end
    end
    if spellID and tooltip.helpStyled then
        if E.CPA and E.CPA.HideGradientBorder then E.CPA.HideGradientBorder(tooltip)
        else controls.ClearTheme(tooltip)end
        if line and tooltip.nativeHelpFont then line:SetFont(unpack(tooltip.nativeHelpFont))end
        tooltip:SetBackdrop(tooltip.nativeBackdrop)
        if tooltip.nativeBackground then tooltip:SetBackdropColor(unpack(tooltip.nativeBackground))end
        if tooltip.nativeBorder then tooltip:SetBackdropBorderColor(unpack(tooltip.nativeBorder))end
        tooltip.helpStyled=nil
    end
    local ok=spellID and pcall(tooltip.SetHyperlink,tooltip,'spell:'..spellID)
    if not ok then
        if line then line:SetFont(selectedFont(),fontSize(11),'')end
        local color=E.HigherContrast and E.HigherContrast() and {1,1,1} or HELP_TEXT
        tooltip:SetText(label or'No spell selected.',color[1],color[2],color[3],1,true)
        setHelpBackdrop(tooltip)
        tooltip.helpStyled=true
    end
    tooltip:Show()
end
local function tip(frame,label)
    if not label then return end
    frame.tooltipText=type(label)=='string'and label or nil
    frame.configTooltipContent=type(label)=='function'and label or nil
    if frame.configTooltipBound then return end
    frame.configTooltipBound=true
    frame:SetScript('OnEnter',showConfigTooltip)
    frame:SetScript('OnLeave',E.HideConfigTooltip)
    if frame.HookScript then frame:HookScript('OnHide',E.HideConfigTooltip)end
end
E.ConfigWidgets.tip=tip
function E.ConfigReturnButton(panel,destination,width)
    local control=button(panel,'Open settings',width or 96,function()
        local module,section=destination()
        if not module then return end
        local setup=E.Setup
        if setup and setup.globalLayout then
            local ok,message=setup.Finish()
            if not ok then if message then E.Print(message)end;return end
        elseif setup and setup.layoutEditing then
            if InCombatLockdown()then E.Print('Open settings after combat.');return end
            setup.ClosePreviews()
        end
        panel:Hide()
        E.OpenConfig()
        if not(section and E.SelectConfigSection and E.SelectConfigSection(module,section))then E.SelectConfigPage(module)end
    end)
    tip(control,function()
        local module,section=destination()
        local route=byID[module]
        local name=route and route.title
        local schema=C.schemas and C.schemas[module]
        for _,entry in ipairs(schema and schema.sections or{})do
            if (entry.id or entry.title)==section then return 'Open '..name..' / '..entry.title..'.'end
        end
        return name and 'Open '..name..' settings.' or 'Open Storm UI settings.'
    end)
    return control
end
local moduleHelp={
 general='Enables the selected general utilities. Each feature below keeps its own switch.',
 nameplates='Customize the size, name, health text and aura icons on enemy nameplates.',
 playerframe='Customize the player, target and focus frames.',
 auras='Show player buffs and debuffs and track missing buffs, active buffs, and procs.',
 resources='Show health, power, shield and timer bars around the character.',
 bags='Customize carried bags and bank sorting.',
 gameplay='Enable the selected camera, weather and NPC settings.',
 chat='Customize chat colors, history and shortcuts.',
 interface='Customize experience, character and profession windows, quest log tools, and game notices.',
 alerts='Show loss-of-control effects and send the announcements you choose.',
 cooldowns='Customize cooldown numbers and swipes on actions, gear and nameplates.',
}
local help={
 general={
  ['Show minimap button']='Left-click for settings. Right-click to arrange or lock frames. Hover for equipment sets and quick actions.',
  ['Use shared profile']='Uses an account-wide module profile for this character instead of its personal profile. Other characters change only if assigned to Shared. Font and config-window preferences remain account-wide.',
 },
 interface={
  ['minimapLayout.enabled']='Customize your minimap with a saved position, scale, mouse-wheel zoom and an attached clock. Button hiding and ping names have separate controls.',
  ['minimapButtons.zoom']='Hides the minimap plus/minus buttons while the enhanced layout is enabled; mouse-wheel zoom remains available. Uncheck to show the buttons.',
  ['minimapButtons.map']='Hides the small world-map button on the enhanced minimap. Uncheck to show it; the map keybinding continues to work.',
  ['minimapPing.enabled']='Briefly displays who pinged the minimap, using their class color. Uncheck to leave only the normal ping marker.',
  ['tooltipStyle.enabled']='Applies the configured tooltip scale, position, health-bar and detail choices. Disable to release this tooltip styling; item-ID information from other addons remains separate.',
  ['tooltipStyle.hideHealth']='Hides the unit-health bar attached to styled tooltips. Uncheck to keep that health bar visible.',
  ['tooltipDetails.target']='Adds the hovered unit\'s current target to its tooltip while tooltip enhancements are active.',
  ['tooltipDetails.ownRank']='Adds your own guild rank to the styled player tooltip when available.',
  ['tooltipDetails.otherRank']='Adds other players\' guild ranks to styled tooltips when available.',
  ['tooltipCombat.hide']='Hides tooltips during combat. Turn off to allow normal combat tooltips; the Shift override below can temporarily reveal them.',
  ['tooltipCombat.shift']='Allows holding Shift to reveal a tooltip while combat hiding is enabled.',
  ['actionLabels.hotkeys']='Hides keybinding text on action buttons. Uncheck to restore the normal keybinding labels.',
  ['actionLabels.macros']='Hides macro-name text on action buttons. Uncheck to restore those names.',
  ['characterSheet.durability']='Adds durability information to equipment in the character sheet. Uncheck to remove the additional readout.',
  ['characterSheet.vanity']='Shows the available vanity controls on the character sheet. Uncheck to hide the extra controls.',
  ['dressup.enabled']='Enlarges and enhances the dressing-room preview. Disable to release the enhanced dressing-room layout.',
  ['dressup.hideStats']='Hides the extra dressing-room stat area while the enhanced preview is active.',
  ['professions.enabled']='Uses the wider two-pane profession window with its search and recipe layout. Disable to release that profession-window layout.',
  ['trainers.enabled']='Expands the trainer window. Turn on Train All separately to add that button.',
  ['trainers.trainAll']='Adds the Train All button to an enhanced trainer window. It performs an action only when clicked.',
  ['errorLayout.enabled']='Uses the chosen compact error-message area and faster fade. Disable to restore the captured normal error-area size and duration.',
  ['errorLayout.compact']='Reduces the red error-message area to a compact single-line height while the error layout is enabled.',
  ['errorLayout.quickFade']='Fades error notices after one second while the error layout is enabled. Uncheck to use their normal visible time.',
  worldMapCoords='Shows integer cursor coordinates on the world-map footer. Uncheck to hide this readout.',
 },
 bags={
  ['search.enabled']='Adds the bag search box and dims items that do not match. Open bank storage is included while the bank is open. Disable to remove the search and clear filtering.',
  ['vendorSell.enabled']='Automatically sells eligible junk when a merchant opens, respecting exclusions. Hold Shift to skip. Disable for manual selling.',
  ['vendorRepair.enabled']='Automatically repairs at repair merchants using personal gold. Hold Shift to skip. Disable for manual repairs.',
  ['fastLoot.enabled']='Speeds up taking loot from the loot window. Disable to leave loot timing to the normal interface.',
  groupSimilar='Groups matching item categories during organization. Bag eligibility, affinities and reserved positions still apply.',
  qualityFirst='Places higher-quality items before lower-quality items within their category, ahead of subcategory sorting. Bag restrictions and affinities remain respected.',
  sortByValue='Uses item value as a sorting preference when organizing matching groups. Disable to omit the value preference.',
  equipmentQualityBorders='Adds quality-colored borders to equippable items in supported inventory displays. Existing Blizzard quest-item borders are preserved.',
 },
 gameplay={
  ['quests.enabled']='Automatically accepts and turns in eligible quests using the choices below. Disable to keep quest interaction manual.',
  ['quests.accept']='Automatically accepts available quests while quest automation is enabled.',
  ['quests.turnIn']='Automatically completes eligible quests while quest automation is enabled.',
  ['quests.requireKey']='Requires the selected modifier for automated quest handling instead of running it unconditionally.',
  ['gossip.enabled']='Automatically advances supported gossip interactions. Disable to choose gossip options manually.',
  ['camera.enabled']='Extends the allowed camera zoom distance. It does not force the camera to zoom out immediately.',
  ['weather.enabled']='Applies the selected weather density. Disable to release this weather override.',
 },
 chat={
  ['colors.classNames']='Colors player names in chat by class. Uncheck to leave their normal chat colors.',
  ['colors.raid']='Uses a common group-chat color for the supported group channels. Uncheck to retain their normal channel colors.',
  ['history.extended']='Increases retained chat scrollback. Uncheck to return to the normal history limit.',
  ['history.restore']='Saves and restores supported chat messages across interface reloads and logins. Uncheck to stop chat-history restoration.',
  ['layout.buttons']='Hides the chat-frame buttons. Uncheck to restore their normal visibility.',
  ['layout.unclamp']='Allows chat windows closer to the screen edges. Uncheck to restore normal screen clamping.',
  ['layout.resize']='Drag the main chat tab to resize the chat window.',
  ['input.arrows']='Allows arrow-key editing in the chat input without requiring Alt. Uncheck for the normal input behavior.',
  ['input.invite']='Alt-click a player name in chat to invite them.',
 },
 nameplates={
  npNameHoverFull='Returns NPC name text to full size when hovering either the unit or its identified nameplate. Otherwise it uses the configured smaller name size.',
  npAlwaysHealth='Keeps abbreviated health centered inside enemy health bars. Uncheck to use the separate hover-health option instead.',
  npHoverHealth='Shows abbreviated health inside the health bar only while hovered, unless Always show HP is enabled.',
  npFitCollision='Uses the displayed plate size for nameplate spacing. Uncheck to retain the native collision dimensions; the client still places the plates.',
  npOpaque='Keeps displayed nameplates fully opaque instead of inheriting native fading. Uncheck to let the client control opacity.',
  npAggroGlow='Shows a red glow that fades upward from the nameplate when Blizzard indicates threat. The glow follows the nameplate scale.',
  npDots='Enables the custom buff and debuff icon rows. Their individual switches and filters below still apply.',
  npDebuffs='Shows harmful effects on identified enemies using the debuff row and its filters.',
  npOnlyMine='Limits the enemy debuff row to effects cast by your player. Enemy-buff filtering is unchanged.',
  npDebuffsListedOnly='Limits debuffs to the editable spell-ID list, including matching ranks. Uncheck to allow other debuffs that pass the remaining filters.',
  npBuffs='Shows beneficial effects on identified enemies using the separate buff row.',
  npMajorBuffsOnly='Limits enemy buffs to the editable major-buff spell list. Uncheck to show other buffs that pass the row settings.',
  npHoverIconGrow='Enlarges aura icons while hovering the unit or its identified nameplate. Their configured normal size is used otherwise.',
  npNameHoverColorEnabled='Uses the selected hover color for an enemy name while either its model or plate is hovered. Uncheck to retain normal name coloring.',
 },
 playerframe={
  expandedHealth='Uses the expanded health-bar style for player and target frames, keeping the target name above its frame. Disable to restore the regular frame style.',
  playerCombatGlow='Shows a fitted red combat glow on the player frame in either regular or expanded style. Uncheck to hide this added glow.',
  priestPlayerValues='Shows Storm UI health and power values on the player frame. Disable to release these added readouts.',
  priestTargetValues='Shows Storm UI health and power values on the target frame. Disable to release these added readouts.',
  priestPortrait='Replaces the player portrait with the highest-priority tracked buff icon while it is active. Disable to keep the normal portrait.',
  priestPortraitTimer='Shows the remaining duration on the active portrait-buff icon. Uncheck to keep the icon without its countdown.',
  priestAbsorbSchoolColor='Colors absorb indicators by spell school, such as yellow for Holy. Disable to use the configured static custom color.',
  ['nativeHealPrediction.enabled']='Shows incoming-heal overlays on the selected native unit frames. Direct heals and HoTs remain separately selectable below. Disable to hide this prediction overlay.',
  ['nativeHealPrediction.direct']='Adds pending direct heals to the prediction overlay. Uncheck to omit direct heals while keeping enabled HoT predictions.',
  ['nativeHealPrediction.hots']='Adds remaining heal-over-time predictions with their distinct green treatment. Uncheck to omit HoTs while keeping enabled direct-heal predictions.',
  priestRangeTint='Adds a red corner when the spell is out of range. With mouseover casting active, checks the valid mouseover unit first.',
  priestManaTint='Adds a small blue corner to action buttons when the spell lacks sufficient mana. It uses the shared corner size and opacity.',
  castBarHideEffects='Hides the native cast bar\'s finish effect while its customization is enabled.',
  castBarHideSpark='Hides the native cast bar\'s moving spark while its customization is enabled. The Resources comet is controlled separately.',
  castBarRoundedBorder='Uses stepped corner pieces for the customized native cast-bar border. Disable to use straight corners.',
  priestFiveSecond='Shows a white countdown and a fill in the player level circle during the five-second mana lockout.',
  priestFiveSecondAlways='Shows a repeating two-second fill while regenerating mana and syncs it to observed mana gains.',
  ['nativeAppearance.enabled']='Applies the selected native frame class colors and hit-indicator choices. Individual player and target color switches stay independent.',
  ['nativeAppearance.player']='Uses player-class coloring on your own frame. Disable to use its normal hostility-based coloring.',
  ['nativeAppearance.target']='Uses class coloring for player targets. NPCs continue using hostility colors.',
  ['nativeAppearance.hideHits']='Hides native damage/healing hit numbers over unit portraits while frame appearance enhancements are enabled.',
  ['nativeHealPrediction.enabled']='Displays incoming direct heals and tracked HoTs on the selected native unit frames. The chosen unit and heal-type switches still apply.',
  ['nativeHealPrediction.direct']='Shows predicted incoming direct heals. Uncheck to omit direct-heal prediction while keeping selected HoT indicators.',
  ['nativeHealPrediction.hots']='Shows tracked heal-over-time information on the selected native health bars.',
 },
 resources={
  ['health.enabled']='Shows the health segment meter. Its timers remain controlled by their own lane assignments.',
  ['mana.enabled']='Shows the active power segment: mana, energy or rage as appropriate. Druid form and extra-mana choices remain below.',
  ['shield.enabled']='Enables shield tracking and the selected separate or merged shield display. Its duration lanes are configured independently.',
  ['lanes.enabled']='Enables configurable timer and special lanes around the segments. Each lane keeps its own active sources and priority list.',
  ['common.animation']='Smoothly animates resources being gained or lost. Uncheck for immediate segment updates; values remain the same.',
  ['health.shieldFade']='Dims the health display while a tracked shield is active. Uncheck to use the normal health-display opacity.',
  ['health.lowHealthOpacity']='Keeps the health display fully opaque when health is at or below 25%, even when its usual visibility mode would dim it.',
  ['common.textEnabled']='Shows status values for the health, power and shield meters together. Uncheck to hide these readouts without hiding the bars.',
  ['common.abbreviated']='Uses compact values such as 3.5k instead of full numeric values for the resource readouts.',
  ['common.warnings']='Enables configured low-health and low-mana text warnings. Uncheck to keep the normal readout appearance.',
  statusTextInherit='Uses each segment\'s active color for its readout. Disable to use the separate text-color controls.',
  segmentTint='Colors the portion of a pill currently being gained or lost during its transition animation.',
  oocFade='Uses the selected out-of-combat opacity for resource displays that support it. Combat restores their normal opacity.',
  ['mana.spiritTapText']='Highlights the mana readout during Spirit Tap, using its mana-tick pulse and configured highlight color.',
  druidActivePower='Shows energy in Cat Form and rage in Bear Form in the main power segment. Disable to keep that segment displaying mana.',
  druidManaReadout='Adds remaining caster mana to the Cat/Bear power readout. Caster form keeps its normal mana value.',
  ['lanes.compact']='Uses the nearest free timer slot beside a segment when other lanes are inactive. Active lanes keep their assigned occupied slot.',
  ['lanes.timingGuides']='Adds the subtle end-of-cast and swing timing zones. This is a visual reference and does not change the client\'s spell queue.',
  ['lanes.flashEnabled']='Allows the selected spell entries to flash below their remaining-duration threshold. Entries without flashing enabled remain steady.',
  ['shield.flashExpiringShield']='Flashes the shield segments when less than five seconds remain. The shield readout itself stays steady.',
  ['shield.stackedReadout']='In merged mode, places shield above health with separate colors and units. Disable for the compact health/shield line.',
  healPrediction='Highlights the health segments expected to be restored by incoming healing. Disable to show only current health.',
 },
 auras={
  countdownDisplay='Choose where countdowns appear on both player aura rows and whether they show outside combat.',
  thickTextOutline='Uses a thick outline on aura stack and duration text to separate it from the icon artwork. Disable for the normal outline.',
  showWeaponEnchants='Places active temporary main-hand and off-hand weapon enhancements before ordinary buffs in the custom buff row.',
  priestDebuffBackground='Colors the backdrop behind visible debuffs using the configured debuff type priority.',
  ['trackers.sounds']='Allows only the sounds configured on individual missing-buff/proc entries. Uncheck to keep these trackers silent.',
  ['trackers.emotes']='Allows the emotes configured on tracker entries when their real start/end or cast conditions occur. Uncheck to disable these automatic emotes.',
  ['trackers.missing.enabled']='Shows reminders for learned, usable player buffs that are missing. The configured class filter and priority order apply; outside combat, icons can self-cast the highest learned rank.',
  ['trackers.procs.enabled']='Shows the configured active procs and major buffs affecting your player, in priority order.',
  ['trackers.procs.showDuration']='Adds remaining-duration text to active proc and major-buff icons. Uncheck to leave the icons without countdown text.',
 },
 cooldowns={
  text='Adds cooldown numbers to the supported icons selected below. Global-cooldown-only timers are excluded.',
  actions='Includes action-bar ability cooldowns in the number display.',
  equipment='Includes equipped-item and Gear Rack cooldowns in the number display.',
  nameplates='Includes timer numbers on supported nameplate aura icons.',
  fit='Shrinks cooldown text when needed to keep it inside its icon. The configured text size remains the upper limit.',
  decimals='Shows tenths of a second during the last three seconds of a cooldown.',
  swipe='Keeps the native radial cooldown swipe visible with the selected opacity. Uncheck to hide the swipe while retaining enabled numbers.',
  npSwipe='Shows radial duration swipes on nameplate aura icons.',
 },
 alerts={
  ['loc.enabled']='Shows the loss-of-control icon, effect name and remaining time when tracked crowd control affects your player.',
  ['loc.enableAnimations']='Plays the Loss of Control intro animation when an effect appears. Disable for a static arrival.',
  ['loc.enablePulse']='Pulses the Loss of Control display when tracked effects overlap.',
  ['loc.dynamicTextOn']='Allows the original Loss of Control renderer to adjust label placement for its active effect display.',
  ['loc.timerDecimal']='Includes decimal precision in the displayed Loss of Control timer.',
  ['loc.soundEnabled']='Plays the original alert sound when the loss-of-control display activates. Uncheck for a silent display.',
  ['announcements.timer']='Includes the remaining control-effect duration in announcements when the message template uses {timer}.',
  ['low.enabled']='Announces the configured low-resource message only when its threshold, combat/group conditions and potion requirements are met.',
  ['low.requirePotion']='Requires the listed potion items to be on cooldown before sending the low-resource alert.',
  ['low.combatOnly']='Allows the low-resource alert only during combat.',
 },
}
local function configHelp(module,field)
    if type(field.tooltip)=='function'then local ok,value=pcall(field.tooltip);if ok and type(value)=='string'then return value end
    elseif field.tooltip then return field.tooltip end
    local key=field.key or'';local label=field.label or key
    if key=='enabled'and moduleHelp[module]then return moduleHelp[module]end
    local found=help[module]and(help[module][key]or help[module][label]);if found then return found end
    if module=='playerframe'and(field.type==nil or field.type=='toggle')and key:find('^priestAbsorb')then return 'Shows the absorb amount for '..label:lower()..' using the shared shield fill and color settings. Full-health shields use the edge indicator. Disable to hide this unit\'s added absorb display.'end
    if module=='playerframe'and(field.type==nil or field.type=='toggle')and key:find('^nativeHealPrediction%.')then return 'Includes '..label:lower()..' in the shared incoming-heal and HoT display. Disable to leave this unit without the added prediction overlay.'end
    if module=='auras'then
        if key:find('^flash')then return 'Flashes icons in this aura row as their remaining duration enters the configured expiration window. Uncheck to keep the row steady.'end
        if key:find('^hideBlizzard')then return 'Hides the corresponding original Blizzard aura icons while the replacement row is enabled. Uncheck to keep the original icons visible as well.'end
        if key:find('^hide.+Stacks$')then return 'Hides stack-count text on this aura row. Uncheck to show stack counts when the effect has more than one stack.'end
        if key:find('^hide.+Timers$')then return 'Hides remaining-duration text on this aura row. Uncheck to show the configured duration readout.'end
        if key:find('^hide.+Swipe$')then return 'Hides the radial duration sweep on this aura row. Uncheck to show the sweep; timer text is controlled separately.'end
    end
    if module=='alerts'and key:find('^announcements%.types%.')then return 'Announces when this type of control effect affects your player, using the shared channel and message template. Uncheck to silence this effect type.'end
    local kind=field.type or'toggle'
    if kind=='toggle'then
        local rest=label:match('^Hide (.+)');if rest then return 'Hides '..rest..'. Uncheck to restore the normal display.'end
        rest=label:match('^Show (.+)');if rest then return 'Displays '..rest..' when this module is active. Uncheck to hide this added display.'end
        rest=label:match('^Flash (.+)');if rest then return 'Flashes '..rest..' while its warning condition is active. Uncheck to keep the display steady.'end
        rest=label:match('^Use (.+)');if rest then return 'Uses '..rest..' for this feature. Uncheck to retain its standard behavior.'end
        return label..'. Check to apply this option while the module is enabled; uncheck to leave its normal behavior.'
    elseif kind=='select'then return 'Choose '..label:lower()..' from the menu. The field shows the current selection.'
    elseif kind=='color'then return 'Changes '..label:lower()..'. The swatch previews the selected color'..(field.alpha and' and opacity'or'')..'; Cancel restores the previous value.'
    elseif kind=='range'or kind=='number'then return 'Adjusts '..label:lower()..'. Drag the slider or enter a value and press Enter.'
    elseif kind=='text'then return 'Enter '..label:lower()..' and press Enter to save. Escape restores the saved value.'end
    return label
end
function E.ConfigValueText(value,options,unit)
    if value==nil then return end
    local option=options and options[value]
    if type(option)=='string'then return option end
    local kind=type(value)
    if kind=='boolean'then return value and'On'or'Off'end
    if kind=='number'then return ('%g'):format(value)..(unit or '')end
    if kind=='string'then return value~=''and value or 'None'end
    if kind=='table'then
        local r,g,b=C.Color(value)
        local function byte(channel)return math.floor(math.max(0,math.min(1,channel))*255+.5)end
        return ('|cff%02x%02x%02x■|r #%02X%02X%02X'):format(byte(r),byte(g),byte(b),byte(r),byte(g),byte(b))
    end
end
function E.ConfigOverrideValueText(module,field)
    local override=field.override
    if type(override)=='function'then return end
    if not override and not field.inherit then return end
    local source=override or field
    local key=override and override.key or field.inherit
    local fallback=source.default
    if source.getDefault then fallback=source.getDefault()end
    local value=get(source.module or field.module or module,key,fallback)
    local unit=source.unit or (not override and field.label and field.label:find('(%)',1,true)and '%'or nil)
    return E.ConfigValueText(value,source.options,unit),override and override.label or field.inheritLabel or 'Shared value'
end
function E.ConfigOverrideText(module,field)
    if type(field.override)=='function'then return field.override(module,field)end
    local value,label=E.ConfigOverrideValueText(module,field)
    if value then return label..'\n  '..value end
end
function E.ConfigTooltip(module,field,helpOnly)
    local message=configHelp(module,field)
    local inherited=not helpOnly and E.ConfigOverrideText(module,field)
    if inherited then return message and (message..'\n\n'..inherited)or inherited end
    return message
end
local function rgba(v)
    v=type(v)=='table'and v or{1,1,1,1}
    return v.r or v[1]or 1,v.g or v[2]or 1,v.b or v[3]or 1,v.a or v[4]or 1
end
local function hexRGB(value)
    local hex=type(value)=='string'and value:gsub('^#','')
    if not hex or not hex:match('^%x%x%x%x%x%x$')then return 1,1,1 end
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255
end
local function fieldValue(module,field)
    local value=get(module,field.key)
    if value~=nil then return value end
    local fallback=field.getDefault and field.getDefault()
    if fallback==nil then fallback=field.default end
    if field.inherit then return get(module,field.inherit,fallback)end
    return fallback
end
local function openColor(module,field,refresh,context)
    local key=field.key
    local hadOverride=(context and context.get()or get(module,key))~=nil
    local old=(context and context.get()or fieldValue(module,field))or{1,1,1,1}
    local function set(value)
        if context then context.set(value)else changed(module,key,value)end
    end
    local original,r,g,b,a,alpha,hash
    if field.hexColor then
        original=old;r,g,b=hexRGB(old);a=1
    else
        original={};for k,v in pairs(old)do original[k]=v end
        hash=old.r~=nil or old.g~=nil
        alpha=not field.rgbOnly and(old.a~=nil or old[4]~=nil or field.alpha)
        r,g,b,a=rgba(old)
    end
    local initializing=true
    local function update()
        if initializing then return end
        local rr,gg,bb=ColorPickerFrame:GetColorRGB()
        if field.hexColor then
            local hex=string.format('%02X%02X%02X',math.floor(rr*255+.5),math.floor(gg*255+.5),math.floor(bb*255+.5))
            set(hex);refresh();return
        end
        local aa=alpha and OpacitySliderFrame and 1-OpacitySliderFrame:GetValue()or a
        local value={};for k,v in pairs(original)do value[k]=v end
        if hash then value.r=rr;value.g=gg;value.b=bb;if alpha then value.a=aa end
        else value[1]=rr;value[2]=gg;value[3]=bb;if alpha then value[4]=aa end end
        set(value);refresh()
    end
    ColorPickerFrame:Hide()
    ColorPickerFrame.stormColorOwner=context and context.owner or nil
    ColorPickerFrame.func=update;ColorPickerFrame.opacityFunc=update
    ColorPickerFrame.cancelFunc=function()
        if field.getDefault and not hadOverride then set(nil)
        else set(original)end
        refresh()
    end
    ColorPickerFrame.hasOpacity=not not alpha;ColorPickerFrame.opacity=1-a
    ColorPickerFrame.previousValues={r,g,b,1-a};ColorPickerFrame:SetColorRGB(r,g,b)
    if alpha and OpacitySliderFrame then OpacitySliderFrame:SetValue(1-a)end
    ColorPickerFrame:Show()
    initializing=false
    if ColorPickerFrame.Raise then ColorPickerFrame:Raise()end
end
local function runAction(page,module,field,anchor)
    if field.menu then
        E.ResourceChoiceMenu(anchor,field.menu(),nil,function(value)
            field.choose(value)
            if page.refresh then page.refresh()end
        end)
        return
    end
    local name=field.method or field.action
    if type(name)=='function'then
        local ok,message=name()
        if ok==false and message then E.Print(message)end
        if page.refresh then page.refresh()end
        return
    end
    if E.Setup and E.Setup.StartArrangement and field.arrange then
        local ok,message=E.Setup.StartArrangement(field.arrange)
        if not ok and message then E.Print(message)end
        return
    end
    local owner=object(field.module or module);local fn=owner and owner[name or'']
    if not fn then E.Print('This control is unavailable until its module loads.');return end
    if name=='SetUnlocked'or name=='Unlock'then
        local locked=owner.IsUnlocked and owner.IsUnlocked()or owner.unlocked
        local wanted=not locked
        if wanted and InCombatLockdown()then E.Print('Unlock positions after combat.');return end
        local ok,message=fn(wanted)
        if ok==false and message then E.Print(message)end
    else fn()end
    if page.refresh then page.refresh()end
end
local NUMERIC_UNIT_GUTTER=24
local function numericLayout(row,mode)
    local n=row.numeric;if not n or n.mode==mode then return end;n.mode=mode
    local label,slider,edit=n.label,row.input,row.edit
    label:ClearAllPoints();slider:ClearAllPoints();edit:ClearAllPoints()
    label:SetJustifyV('MIDDLE')
    row:SetWidth(340);label:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3);label:SetSize(142,24);label:SetText(n.caption)
    slider:SetPoint('TOPLEFT',row,'TOPLEFT',154,-6);slider:SetSize(100-row.unitGutter,18)
    edit:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6-row.unitGutter,-3);edit:SetSize(70,24)
end
local function pairAxis(row)
    if not row.numeric then return end
    local key=row.field.key or''
    local stem,axis=key:match('^(.-)([XYxy])$')
    if not stem then stem,axis=key:match('^(.-)([XYxy])Offset$');if stem then stem=stem..'Offset'end end
    return stem,axis and axis:upper()
end
local function pairControls(rows)
    for i=1,#rows-1 do
        local x,y=rows[i],rows[i+1]
        if not x.pairedWith and not x.pairedRow and not y.pairedWith then
            local a,axis=pairAxis(x);local b,other=pairAxis(y)
            if a and a==b and axis=='X'and other=='Y'and x.module==y.module then
                x.pairedRow=y;y.pairedWith=x
            end
        end
    end
end
local function layoutControlRows(rows,applicable,place,match,widePairs)
    pairControls(rows)
    local count=0
    for _,row in ipairs(rows)do if not row.pairedWith then
        local other=row.pairedRow
        local a=applicable(row);local b=other and applicable(other)
        local am=a and(not match or match(row));local bm=b and(not match or match(other))
        if a and b and(am or bm)then
            numericLayout(row,'normal');numericLayout(other,'normal');row:Show();other:Show()
            if widePairs==false then place(row,nil,30);place(other,nil,30)else place(row,other,30)end
            count=count+2
        else
            if am then numericLayout(row,'normal');row:Show();place(row,nil,row.layoutHeight);count=count+1 else row:Hide()end
            if other then if bm then numericLayout(other,'normal');other:Show();place(other,nil,other.layoutHeight);count=count+1 else other:Hide()end end
        end
    end end
    return count
end
local function placeSectionResets(rows,parent,right,y,applicable,match)
    local edge=right
    for _,row in ipairs(rows)do
        if row.sectionReset and applicable(row)and(not match or match(row))then
            local width=row.input:GetWidth()
            row:ClearAllPoints();row:SetPoint('TOPLEFT',parent,'TOPLEFT',edge-width,y)
            edge=edge-width-6
        end
    end
    return edge~=right and ACTION_HEIGHT+2 or 0
end
local function spellSearchButton(parent,open)
    local control=button(parent,'Search spells',98,open)
    tip(control,'Search by spell name or ID.')
    return control
end
local function colorSwatch(parent,width,height)
    width,height=width or 72,height or 24
    local picker=CreateFrame('Button',nil,parent);picker:SetSize(width,height)
    picker:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
    controls.ThemeBackdrop(picker,{.06,.08,.1,1},{.48,.6,.66,1})
    -- Neutral checkerboard makes the selected alpha visible, including zero.
    local tileWidth,tileHeight=(width-8)/2,(height-8)/2
    for i=0,3 do
        local square=picker:CreateTexture(nil,'ARTWORK');square:SetTexture(WHITE)
        local x,y=i%2,math.floor(i/2);local shade=(x+y)%2==0 and .3 or .65
        square:SetSize(tileWidth,tileHeight)
        square:SetPoint('TOPLEFT',picker,'TOPLEFT',4+x*tileWidth,-4-y*tileHeight)
        square:SetVertexColor(shade,shade,shade,1)
    end
    local swatch=picker:CreateTexture(nil,'OVERLAY');picker.swatch=swatch;swatch:SetTexture(WHITE)
    swatch:SetPoint('TOPLEFT',picker,'TOPLEFT',4,-4);swatch:SetPoint('BOTTOMRIGHT',picker,'BOTTOMRIGHT',-4,4)
    return picker
end
local numericUnits={ms='ms',milliseconds='ms',s='s',sec='s',seconds='s',min='min',minutes='min',
    px='px',pixels='px',yd='yd',yards='yd',['%']='%'}
local function makeControl(page,module,field)
    if field.type=='spelllist'and E.BuildResourceSpellPicker then return E.BuildResourceSpellPicker(page,field)end
    local row=CreateFrame('Frame',nil,page);row:SetWidth(340);row.field=field;row.module=module
    local kind=field.type or'toggle'
    local function value()return fieldValue(module,field)end
    page.controls[#page.controls+1]=row
    if kind=='separator'then
        row.layoutHeight=22
        local label=text(row,field.label or'',6,-4,10,328);controls.TextTone(label,'accent',{.85,.76,.45,1});label:SetHeight(15)
        divider(row,'BOTTOM',1,6,.66);row.refresh=function()end
    elseif kind=='toggle'then
        row.layoutHeight=26
        local b=checkButton(row);b:SetPoint('TOPLEFT',row,'TOPLEFT',6,-7)
        local labelX=30
        if field.itemID then
            local icon=row:CreateTexture(nil,'ARTWORK');icon:SetSize(16,16);icon:SetPoint('TOPLEFT',row,'TOPLEFT',30,-6)
            icon:SetTexture(GetItemIcon and GetItemIcon(field.itemID)or'Interface\\Icons\\INV_Misc_QuestionMark')
            labelX=51
        end
        b.label=text(row,field.label,labelX,-4,10,334-labelX);b.label:SetHeight(22);b.label:SetJustifyV('MIDDLE');b:SetChecked(value())
        if b.SetHitRectInsets then b:SetHitRectInsets(0,-312,-3,-3)end
        b:SetScript('OnClick',function(self) setToggle(module,field,not not self:GetChecked())end)
        row.input=b;row.refresh=function()
            b:SetChecked(value())
            if field.itemID and GetItemInfo then b.label:SetText(GetItemInfo(field.itemID)or field.label)end
        end
        row.toggleLabelX=labelX
        if field.replacement then
            local bar=E.StormBar
            row.layoutHeight=54
            local status=text(row,'',30,-25,10,302)
            local fix=button(row,'Customize',86,function()
                local state=bar.ReplacementState(field.key)
                if state.destination then bar.OpenDestination(state.destination)end
            end)
            fix:SetPoint('TOPLEFT',row,'TOPLEFT',246,-1)
            if b.SetHitRectInsets then b:SetHitRectInsets(0,-215,-3,-3)end
            row.refresh=function()
                local state=bar.ReplacementState(field.key)
                b:SetChecked(state.saved)
                if state.saved or state.eligible then b:Enable()else b:Disable()end
                status:SetText(state.status)
                if state.destination and not InCombatLockdown()then fix:Show()else fix:Hide()end
            end
            b:SetScript('OnClick',function(self)
                bar.SetReplacement(field.key,not not self:GetChecked())
                row.refresh()
            end)
            row.toggleLabelX=nil
            row.refresh()
        end
    elseif kind=='number'or kind=='range'or kind=='integer'then
        local integer=kind=='integer'
        local caption,unitName=field.label:match('^(.-)%s+%(([^()]+)%)$')
        local unit=not field.suffix and numericUnits[unitName]
        if not unit then caption=field.label end
        row.unitGutter=field.suffix and 0 or NUMERIC_UNIT_GUTTER
        row.layoutHeight=30;local label=text(row,caption,6,-3,10,142);label:SetHeight(24);row.label=label
        local edit=editBox(row,integer and 44 or 70,24);row.edit=edit
        if unit then
            local suffix=text(row,unit,0,0,10,30)
            local width=NUMERIC_UNIT_GUTTER
            suffix:ClearAllPoints();suffix:SetPoint('LEFT',edit,'RIGHT',4,0);suffix:SetSize(width,20)
            suffix:SetJustifyV('MIDDLE');controls.TextTone(suffix,'muted',{.74,.8,.84})
            if suffix.SetWordWrap then suffix:SetWordWrap(false)end
            row.unit=suffix
        end
        local slider
        local sliderMap=field.sliderMap
        local function maximum()return type(field.max)=='function'and field.max()or field.max or 100 end
        if integer then
            row.input=edit;row.compactNumber=true
            if field.suffix then
                edit:SetWidth(34)
                edit:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3)
                label:ClearAllPoints();label:SetPoint('LEFT',edit,'RIGHT',4,0)
                row.numberPadding=50
            else edit:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6-row.unitGutter,-3)end
            label:SetJustifyV('MIDDLE')
        else
            fieldSerial=fieldSerial+1;local name='EpochModsCPARange'..fieldSerial
            slider=controls.Slider(row,name);row.input=slider
            if sliderMap then slider:SetMinMaxValues(0,1);slider:SetValueStep(.005)
            else slider:SetMinMaxValues(field.min or 0,maximum());slider:SetValueStep(field.step or 1)end
            row.numeric={label=label,caption=caption};numericLayout(row,'normal')
        end
        local applyLive=field.applyMode=='live' or field.applyMode==nil and field.stableDrag
        local syncing,displayed,key=false
        local dragging,pending,gesture
        local function display(v,keepThumb)
            syncing=true
            if slider then
                if type(field.max)=='function'then
                    local high=maximum();slider:SetMinMaxValues(field.min or 0,high);v=math.min(v,high)
                end
                if not keepThumb then slider:SetValue(sliderMap and sliderMap.toSlider(v)or v)end
            end
            local formatted=string.format((field.step or 1)<1 and'%.2f'or'%.0f',v)
            if formatted=='-0'or formatted=='-0.00'then formatted=formatted:sub(2)end
            edit:SetText(formatted);controls.ClearNumericError(edit);syncing=false
            label:SetText(field.suffix or caption);controls.TextTone(label,'ink')
            if slider and field.valueLabels then local name=field.valueLabels[v];row.numeric.caption=caption..(name and(': '..name)or'');if row.numeric.mode=='normal'then label:SetText(row.numeric.caption)end end
            displayed,key=v,field.key
        end
        local function set(v,fromThumb)
            if syncing then return end
            local low,high,step=field.min or 0,maximum(),field.step or 1
            if v<high then v=low+math.floor((v-low)/step+.5)*step end
            v=math.max(low,math.min(high,v))
            if dragging and fromThumb and not applyLive then pending=v;display(v,true);return end
            local previous=tonumber(value())
            if previous~=v then
                local path=field.key
                changed(module,path,v,dragging and fromThumb)
                local leaf=path:lower()
                if E.SessionReview and previous and not field.onChange and
                    (leaf:match('scale$')or leaf:match('width$')or leaf:match('height$'))then
                    local schema=C.schemas and C.schemas[module]
                    local name=schema and schema.title or module
                    E.SessionReview.Edit(module..'.'..path,name..' · '..caption,previous,v,
                        function()return get(module,path)end,function(old)changed(module,path,old)end,gesture)
                end
            end
            display(v,fromThumb and applyLive)
            if field.onChange and previous~=v then field.onChange(v)end
        end
        if slider then
            slider:SetScript('OnValueChanged',function(_,v)set(sliderMap and sliderMap.fromSlider(v)or v,true)end)
            controls.BindSliderRelease(slider,function()dragging=true;gesture={}end,function(_,commit)
                local draft=pending
                dragging,pending=nil,nil
                if commit and draft then set(draft)
                elseif commit and applyLive then
                    refreshEditedConfig()
                    if module=='resources'and E.RefreshResourceDetails then E.RefreshResourceDetails()end
                elseif draft then display(tonumber(value())or field.min or 0)end
                gesture=nil
            end)
        end
        controls.BindNumber(edit,set,function()display(tonumber(value())or field.min or 0)end)
        row.refresh=function()
            if dragging then return end
            local v=tonumber(value())or field.min or 0
            if not applyLive or displayed~=v or key~=field.key then display(v)end
        end;row.refresh()
    elseif kind=='text'then
        row.layoutHeight=44;local label=text(row,field.label,6,-1,10,328);label:SetHeight(16)
        row.label=label
        local width=(field.spellIcon or field.hexColor) and 92 or (field.findSpell and 220 or 328)
        local edit=editBox(row,width,22);row.input=edit
        edit:SetPoint('TOPLEFT',row,'TOPLEFT',6,-20)
        if field.inlineLabel then
            row.layoutHeight=30
            edit:ClearAllPoints();edit:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3);edit:SetWidth(206)
            label:ClearAllPoints();label:SetPoint('LEFT',edit,'RIGHT',8,0)
            label:SetSize(114,24);label:SetJustifyV('MIDDLE')
        end
        if edit.SetMaxLetters then edit:SetMaxLetters(field.maxLetters or 512)end
        if field.spellIcon then
            local b=CreateFrame('Button',nil,row);row.spellIcon=b;b:SetSize(20,20);b:SetPoint('TOPLEFT',row,'TOPLEFT',108,-21)
            b.art=b:CreateTexture(nil,'ARTWORK');b.art:SetAllPoints(b);b.art:SetTexCoord(.08,.92,.08,.92)
            row.spellName=text(row,'',134,-21,9,93);row.spellName:SetHeight(20);row.spellName:SetJustifyV('MIDDLE')
            tip(b,function()
                local id=tonumber(value())
                if id and GetSpellInfo(id)then return nil,id end
                return 'No spell selected.'
            end)
        end
        local function save(result)
            local errorMessage
            if field.validate then result,errorMessage=field.validate(result)end
            if result==nil then label:SetText(errorMessage or'Invalid value');controls.TextTone(label,'error',{1,.46,.36,1});return end
            changed(module,field.key,result);row.refresh();edit:ClearFocus()
        end
        local function search(anchor)
            if not E.ShowSpellSearch then return end
            E.ShowSpellSearch(anchor,function(id)
                if field.findSpell=='append'then
                    local list=tostring(value()or'')
                    save(list==''and tostring(id) or list..', '..id)
                else save(tostring(id))end
            end)
        end
        if field.spellIcon or field.findSpell=='append'then
            row.searchSpell=spellSearchButton(row,search)
            row.searchSpell:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-20)
        end
        if field.hexColor then
            local picker=CreateFrame('Button',nil,row);row.hexPicker=picker
            picker:SetSize(38,22);picker:SetPoint('TOPLEFT',row,'TOPLEFT',106,-20)
            picker:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=1})
            controls.ThemeColor(picker,'SetBackdropBorderColor',{.48,.60,.66,1},{.72,.82,.90,1})
            picker:SetScript('OnClick',function()openColor(module,field,row.refresh)end)
            tip(picker,'Choose a color or enter a hex value in the field. Cancel restores the previous color.')
        end
        row.refresh=function()
            label:SetText(field.label);controls.TextTone(label,'ink')
            edit:SetText(tostring(value()or''))
            if row.hexPicker then local r,g,b=hexRGB(value());row.hexPicker:SetBackdropColor(r,g,b,1)end
            if row.spellIcon then
                local id=tonumber(value());local name,_,icon
                if id then name,_,icon=GetSpellInfo(id)end
                row.spellIcon.art:SetTexture(icon or'Interface\\Icons\\INV_Misc_QuestionMark')
                row.spellName:SetText(name or'')
            end
        end
        edit:SetScript('OnEnterPressed',function(self)save(self:GetText())end)
        edit:SetScript('OnEscapePressed',function(self)row.refresh();self:ClearFocus()end);row.refresh()
    elseif kind=='select'then
        row.layoutHeight=30;local label=text(row,field.label,6,-3,10,142);label:SetHeight(24);label:SetJustifyV('MIDDLE')
        row.label=label
        local options={};for v,label in pairs(field.options or{})do options[#options+1]={value=v,label=tostring(label)}end
        table.sort(options,function(a,b)if type(a.value)==type(b.value)then return a.value<b.value end;return tostring(a.value)<tostring(b.value)end)
        row.input=dropdown(row,'',180,function()
            E.ResourceChoiceMenu(row.input,options,value(),function(v)changed(module,field.key,v);row.refresh()end)
        end);row.input:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-3);font(row.input:GetFontString(),10)
        row.refresh=function()local label='Choose';for _,v in ipairs(options)do if v.value==value()then label=v.label;break end end;row.input:SetText(label)end;row.refresh()
    elseif kind=='color'then
        row.layoutHeight=30;local label=text(row,field.label,6,-3,10,245);label:SetHeight(24);label:SetJustifyV('MIDDLE')
        local picker=colorSwatch(row);row.input=picker
        picker:SetPoint('TOPRIGHT',row,'TOPRIGHT',-6,-3)
        picker:SetScript('OnClick',function()openColor(module,field,row.refresh)end)
        row.refresh=function()local r,g,b,a=rgba(value());picker.swatch:SetVertexColor(r,g,b,a)end;row.refresh()
    elseif kind=='readout'then
        local height=field.readoutHeight or 28
        row.layoutHeight=height+20
        local label=text(row,field.label,6,-2,10,328);label:SetHeight(16)
        row.readout=text(row,'',6,-20,9,328);row.readout:SetHeight(height)
        row.refresh=function()row.readout:SetText(field.readout and field.readout()or tostring(value()or''))end;row.refresh()
    elseif kind=='action'then
        local method=field.method or field.action
        local isLock=method=='SetUnlocked'or method=='Unlock'
        local function perform(self)runAction(page,module,field,self)end
        row.sectionReset=(type(method)=='string'and method:match('^Reset')~=nil)or(field.label and field.label:match('^Reset')~=nil)
        if row.sectionReset then
            row.input=resetButton(row,field.label,perform)
            row.layoutHeight=ACTION_HEIGHT;row:SetWidth(ACTION_WIDTH)
            row.input:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
        else
            row.layoutHeight=30;row.input=button(row,field.label,field.width,perform)
            row.input:SetPoint('TOPLEFT',row,'TOPLEFT',6,-3)
        end
        row.action=true;row.refresh=function()end
        if isLock or field.caption then
            local b=row.input
            row.refresh=function()
                local owner=object(module)
                local unlocked=isLock and owner and(owner.IsUnlocked and owner.IsUnlocked()or owner.unlocked)
                local caption=field.caption and field.caption()or unlocked and'Lock layout'or field.label
                b:SetText(caption)
            end
        end
    else row.layoutHeight=26;text(row,field.label or'',2,-3,11);row.refresh=function()end end
    row:SetHeight(row.layoutHeight)
    local message
    if field.override or field.inherit then message=function()return E.ConfigTooltip(module,row.field)end
    else message=E.ConfigTooltip(module,field)end
    row:EnableMouse(true);tip(row,message)
    if row.input then tip(row.input,message)end
    if row.edit then
        tip(row.edit,function()
            local content=type(message)=='function'and message()or message
            if not row.numeric then return content end
            local live=field.applyMode=='live'or field.applyMode==nil and field.stableDrag
            local timing=live and'Drag to preview the change. Enter an exact value.'or'Drag and release to apply. Enter an exact value.'
            return content and (content..'\n\n'..timing)or timing
        end)
    end
    if kind=='action'then row.refresh()end
    return row
end
local function sectionHeader(page,title,width,collapsible,icon,coords)
    width=width or 704
    local h=CreateFrame(collapsible and'Button'or'Frame',nil,page);h:SetSize(width,22)
    h.labelX=coords and 22 or 4
    h.label=text(h,title,h.labelX,-3,12,width-h.labelX-(collapsible and 29 or 6));controls.TextTone(h.label,'accent');h.label:SetHeight(18)
    if coords then
        local art=h:CreateTexture(nil,'ARTWORK');art:SetSize(14,14);art:SetPoint('TOPLEFT',h,'TOPLEFT',4,-3)
        art:SetTexture(icon);art:SetTexCoord(unpack(coords));h.classIcon=art
    end
    if collapsible then
        h.indicator=text(h,'+',width-26,-3,12,20);controls.TextTone(h.indicator,'accent',{.88,.71,.43,1})
        h.indicator:ClearAllPoints();h.indicator:SetPoint('TOPRIGHT',h,'TOPRIGHT',-6,-3)
        tip(h,'Expand or collapse this section. The selected state is saved.')
    end
    h.rule,h.ruleRight=divider(h,'BOTTOM',1,0,.72)
    return h
end
local function sectionGrid(width,columns)
    if not columns then return end
    local count=type(columns)=='table'and #columns or columns
    local total=0
    for i=1,count do total=total+(type(columns)=='table'and columns[i]or 1)end
    local usable=width-12*(count-1)
    local grid,left={},0
    for i=1,count do
        local w=usable*(type(columns)=='table'and columns[i]or 1)/total
        grid[i]={left=left,right=left+w};left=left+w+12
    end
    return grid
end
local function rowMinWidth(row)
    if row.action then return row.input:GetWidth()+12 end
    if row.toggleLabelX then return math.min(340,row.toggleLabelX+labelWidth(row.input.label,row.field.label)+8)end
    if row.compactNumber then return labelWidth(row.label,row.field.suffix or row.field.label)+(row.numberPadding or 62)+row.unitGutter end
    return 340
end
local function setGridWidth(row,width)
    if row.toggleLabelX then
        row:SetWidth(width);row.input.label:SetWidth(width-row.toggleLabelX-6)
        if row.input.SetHitRectInsets then row.input:SetHitRectInsets(0,-math.max(0,width-28),-3,-3)end
    elseif row.compactNumber then
        row:SetWidth(width);row.label:SetWidth(width-(row.numberPadding or 62))
    elseif row.action then row:SetWidth(width)end
end
local function spanColumns(grid,first,width)
    local left=grid[first].left
    local last=first
    while last<#grid and grid[last].right-left<width do last=last+1 end
    return last,grid[last].right-left
end
local function addSchemaBlock(page,module,s,schema,hasPreview)
        local small=s.compact==true or #(s.fields or{})<=4
        local collapsible=s.collapsible==true or (((module=='resources'and schema.collapsibleSections~=false)or schema.collapsibleSections==true)and not small and s.collapsible~=false)
        local id=s.id or s.title
        local prefs=EpochModsStormscionDB.configSectionsV3
        local expanded=prefs and prefs[module]and prefs[module][id]==true
        local block={title=s.title,id=id,icon=s.icon,iconCoords=s.iconCoords,fields=s.fields,rows={},visible=s.visible,searchOnly=s.editorOnly,inlineLayout=s.inlineLayout,collapsed=collapsible and not expanded or false,compact=schema.sectionColumns==2 and small and not s.wide,
            buildContent=s.buildContent,searchText=s.searchText,detailColumns=s.detailColumns,showWhenDisabled=s.showWhenDisabled}
        local width=block.compact and 340 or schema.sectionHeaderWidth or 704
        block.header=sectionHeader(page,s.title,width,collapsible,s.icon,s.iconCoords)
        block.grid=sectionGrid(width,s.columns)
        -- Controls are built on first expansion and retained for later reuse.
        local built=false
        block.build=function()
            if built then return end;built=true
            for _,field in ipairs(block.fields or{})do
                if not field.toolbar and not(hasPreview and previewAction(field))then
                    block.rows[#block.rows+1]=makeControl(page,field.module or module,field)
                end
            end
        end
        if collapsible then
            block.header:SetScript('OnClick',function()
                if page.activeFocus then return end
                block.collapsed=not block.collapsed
                local db=EpochModsStormscionDB
                db.configSectionsV3=db.configSectionsV3 or{version=1}
                db.configSectionsV3[module]=db.configSectionsV3[module]or{}
                db.configSectionsV3[module][id]=not block.collapsed
                page.refresh()
            end)
        elseif not block.searchOnly then block.build()end
        page.blocks[#page.blocks+1]=block
    return block
end
local function fieldVisible(module,field)
    if not field then return true end
    if field.visible and not field.visible()then return false end
    local rule=field.visibleWhen
    if not rule then return true end
    local value=get(module,rule.key)
    if rule.notEquals~=nil then return value~=rule.notEquals end
    return value==rule.equals
end
E.ConfigFieldVisible=fieldVisible
local function layoutPage(page)
    local y=page.startY or-79
    local active=not page.hasMaster or E.ModuleEnabled(page.module)
    local focused,detailX,railBottom
    if E.LayoutConfigFocus then y,focused,detailX,railBottom=E.LayoutConfigFocus(page,y,active)end
    page.activeFocus=focused
    local right=page:GetWidth()-8
    for _,control in ipairs(page.headerActions or{})do
        local visible=not control.toolbarSection or not focused or control.toolbarSection==focused.id
        if active and visible and fieldVisible(control.module or page.module,control.field)then
            local left=right-control:GetWidth()
            control:ClearAllPoints()
            control:SetPoint('TOPLEFT',page,'TOPLEFT',left,-1)
            control:Show()
            right=left-ACTION_GAP
        else control:Hide()end
    end
    local editorAfterControls=page.resourceEditor and active and focused and focused.inlineLayout
    if page.resourceEditor and not editorAfterControls then
        if not active or focused then page.resourceEditor:Hide()
        else
            page.resourceEditor:Show();page.resourceEditor.Refresh()
            page.resourceEditor:ClearAllPoints();page.resourceEditor:SetPoint('TOPLEFT',page,'TOPLEFT',8,y);y=y-page.resourceEditor:GetHeight()-10
        end
    end
    local panelColumn,panelHeight=0,0
    local stacked=E.ConfigStacked()
    local compact=compactView()
    local sectionGap=compact and 2 or 6
    for _,block in ipairs(page.blocks)do
        local visible=(active or block.showWhenDisabled)and(not focused or focused==block)and not block.retired
            and not block.searchOnly and(not block.visible or block.visible())
        if not visible then
            block.header:Hide();for _,row in ipairs(block.rows)do row:Hide()end
            if block.content then block.content:Hide()end
        else
        local inline=block.inlineLayout and page.resourceEditor
        if inline then block.header:Hide()else block.header:Show()end
        local paired=not detailX and block.compact and not stacked
        if not paired and panelColumn>0 then y=y-panelHeight-sectionGap;panelColumn=0;panelHeight=0 end
        local top=y;local x=detailX or 8+(paired and panelColumn*364 or 0)
        local width=detailX and(712-detailX)or block.headerWidth or block.header:GetWidth()
        block.headerWidth=block.headerWidth or block.header:GetWidth()
        block.header:SetWidth(width)
        block.header:ClearAllPoints();block.header:SetPoint('TOPLEFT',page,'TOPLEFT',x,y)
        local rowY=inline and y or y-(compact and 22 or 24)
        if block.header.indicator then
            block.header.indicator:SetText(block.collapsed and'+'or'-')
            if focused then block.header.indicator:Hide()else block.header.indicator:Show()end
        end
        if (focused or not block.collapsed)and block.build then block.build()end
        local column,lineHeight=0,0
        local grid=detailX and sectionGrid(width,block.detailColumns)or not stacked and not detailX and block.grid
        local function applicable(row)
            return (focused or not block.collapsed)and fieldVisible(row.module,row.field)
        end
        rowY=rowY-placeSectionResets(block.rows,page,x+block.header:GetWidth()-2,top-block.header:GetHeight()-3,applicable)
        local function finishLine()
            rowY=rowY-lineHeight;column=0;lineHeight=0
        end
        layoutControlRows(block.rows,applicable,function(row,other,height)
            if row.sectionReset then return end
            if height==30 and row.field and row.field.type~='readout' then
                height=compact and 28 or 30
                row:SetHeight(height)
                if other then other:SetHeight(height)end
            end
            if detailX and not grid then
                row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',x,rowY)
                if row.toggleLabelX then setGridWidth(row,width)end
                rowY=rowY-height
                return
            end
            if grid then
                local minWidth=rowMinWidth(row)
                local last,width=spanColumns(grid,column+1,minWidth)
                if width+.01<minWidth and column>0 then finishLine();last,width=spanColumns(grid,1,minWidth)end
                row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',x+grid[column+1].left,rowY)
                setGridWidth(row,width)
                column=last;lineHeight=math.max(lineHeight,height)
                if column==#grid then finishLine()end
                return
            end
            if other and column>0 then finishLine()end
            local left=x+column*364
            if row.toggleLabelX then setGridWidth(row,340)end
            if other and other.toggleLabelX then setGridWidth(other,340)end
            row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',left,rowY)
            if other then other:ClearAllPoints();other:SetPoint('TOPLEFT',page,'TOPLEFT',left+364,rowY)end
            lineHeight=math.max(lineHeight,height);column=column+(other and 2 or 1)
            if column==((stacked or block.compact) and 1 or 2)then finishLine()end
        end,nil,not stacked and not detailX and not block.compact and not grid)
        local header=block.header
        if column>0 then rowY=rowY-lineHeight end
        if block.buildContent then
            if focused or not block.collapsed then
                block.content=block.content or block.buildContent(page)
                local content=block.content
                content:ClearAllPoints();content:SetPoint('TOPLEFT',page,'TOPLEFT',x,rowY)
                if content.Refresh then content.Refresh()end
                content:Show();rowY=rowY-content:GetHeight()
            elseif block.content then block.content:Hide()end
        end
        if inline and editorAfterControls then
            local editor=page.resourceEditor
            editor:ClearAllPoints();editor:SetPoint('TOPLEFT',page,'TOPLEFT',x,rowY-8)
            editor:Show();editor.Refresh();rowY=rowY-editor:GetHeight()-8
        end
        header.label:SetWidth(math.max(54,header:GetWidth()-header.labelX-(header.indicator and 29 or 2)-5))
        if paired then
            panelHeight=math.max(panelHeight,top-rowY);panelColumn=panelColumn+1
            if panelColumn==2 then y=top-panelHeight-sectionGap;panelColumn=0;panelHeight=0 end
        else y=rowY-sectionGap end
        end
    end
    if panelColumn>0 then y=y-panelHeight-sectionGap end
    if railBottom then y=math.min(y,railBottom)end
    page.contentHeight=math.max(526,-y+12);page:SetHeight(page.contentHeight)
    local f=E.configWindow;if f.pages[f.selectedTab]==page and not(f.searchResults and f.searchResults:IsShown())then
        if E.ConfigSearch then E.ConfigSearch.UpdateVisibility(page)end
        f.content:SetHeight(page.contentHeight);f.UpdateScrollRange()
    end
end
local sectionPriority={
    bags={'unified','Sorting','search','Equipment quality borders','Hearthstone position'},
    resources={'layout','segments','text','lane_appearance','shield'},
    nameplates={'appearance','debuffs','buffs','auraIcons'},
    playerframe={'Health and power bars','Health and power values','Portraits','healing_link','Visibility outside combat',
        'Five-second rule','power_tickers','Blizzard cast bar','Action button range and mana'},
    auras={'Buffs','Both aura rows','Debuffs','Debuff backdrop','Debuff type colors','Debuff type priority',
        'Blizzard aura frames'},
    auraTrackers={'tracker_spells_1','tracker_spells_2','tracker_combatTimers','tracker_triggers','tracker_colors','tracker_missing','tracker_procs','tracker_priorityDebuffs','tracker_cooldowns','tracker_effects'},
    alerts={'Loss of Control','control_categories','Incoming control announcements','Announce selected effects',
        'Outgoing interrupts','Low resource and potion cooldown','Announcement routing','Troubleshooting'},
    automation={'autoSort','fastloot','sell','repair','consumableMacros','restocking','quests','gossip'},
    chat={'layout','history','input','colors'},
    cooldowns={'cooldown_numbers','cooldown_swipes'},
}
local function orderSections(module,sections)
    local order=sectionPriority[module];if not order then return end
    local rank,original={},{}
    for i,key in ipairs(order)do rank[key]=i end
    if module=='automation'and UnitClass then
        local _,class=UnitClass('player')
        if class then rank['reagents'..class]=#order+1 end
    end
    for i,section in ipairs(sections)do original[section]=i end
    table.sort(sections,function(a,b)
        local x,y=rank[a.id or a.title]or math.huge,rank[b.id or b.title]or math.huge
        if x==y then return original[a]<original[b]end
        return x<y
    end)
end
function E.BuildCPAPage(page,index)
    local route=routes[index]
    local module=route and route.module
    local schema=C.schemas and C.schemas[module]or{}
    page.module=module;page.controls={};page.blocks={};page.built=true;page.focusSections=schema.focusSections
    page.hideFocusPreview=schema.hideFocusPreview
    local title=(route and route.title)or schema.title or 'Module'
    if not next(schema)then
        if not page.missingSchemaPanel then
            local panel=CreateFrame('Frame',nil,page);panel:SetAllPoints(page);page.missingSchemaPanel=panel
            text(panel,title,5,-7,12,704)
            text(panel,'Settings are unavailable because this module did not finish loading. Check the first addon error, then retry.',5,-34,10,704):SetHeight(45)
            local retry=button(panel,'Retry settings',nil,function()page.refresh()end);retry:SetPoint('TOPLEFT',panel,'TOPLEFT',5,-86)
        end
        page.missingSchemaPanel:Show()
        page.refresh=function()if C.schemas and C.schemas[module]and next(C.schemas[module])then E.BuildCPAPage(page,index)end end
        page.contentHeight=526;page:SetHeight(526);return
    end
    if page.missingSchemaPanel then page.missingSchemaPanel:Hide()end
    page.hasMaster=hasModuleMaster(schema);page.headerActions={}
    local master=checkButton(page);master:SetPoint('TOPLEFT',page,'TOPLEFT',5,-2)
    text(master,'Enable '..title,25,-2,11,550);if not schema.noMaster then master:SetChecked(E.ModuleEnabled(module))end
    if master.SetHitRectInsets then master:SetHitRectInsets(-3,-math.min(300,#title*7+52),-3,-3)end
    master:SetScript('OnClick',function(self)changed(module,'enabled',not not self:GetChecked())end);page.enabled=master
    if not page.hasMaster then master:Hide();text(page,title,5,-7,12,704)end
    local description=schema.description or schema.note
    page.description=description;page.startY=-38
    tip(master,description or E.ConfigTooltip(module,{key='enabled',label='Enable '..title}))
    local previewOwner=object(module);local hasPreview=previewOwner and type(previewOwner.Preview)=='function'
    local lockAction
    if not schema.hideActions then
        for _,action in ipairs(schema.actions or{})do
            local method=action.method or action.action
            if method=='SetUnlocked'or method=='Unlock'then lockAction=action;break end
        end
        if not lockAction and previewOwner and previewOwner.Unlock then
            lockAction={label='Unlock / lock positions',method='Unlock'}
        end
    end
    local actions={}
    if not schema.hideActions then
        for _,action in ipairs(schema.actions or{})do if action~=lockAction and not previewAction(action)then actions[#actions+1]=action end end
        if #actions==0 and previewOwner and previewOwner.ResetPositions then actions[1]={label='Reset positions',method='ResetPositions'}end
    end
    local function addHeaderRow(action,section)
        local row=makeControl(page,action.module or module,action)
        row.toolbarSection=section
        local width=row.input:GetWidth()
        row.layoutHeight=ACTION_HEIGHT;row:SetSize(width,row.layoutHeight)
        row.input:ClearAllPoints();row.input:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
        page.headerActions[#page.headerActions+1]=row
        return row.input
    end
    if #actions==1 and(actions[1].method or actions[1].action)=='ResetPositions'then
        local action=table.remove(actions,1)
        page.resetPosition=addHeaderRow({type='action',label=action.label,method='ResetPositions',visible=action.visible})
    end
    if lockAction then
        page.lock=addHeaderRow({type='action',label=lockAction.toolbarLabel or 'Arrange frames',width=108,method=lockAction.method or lockAction.action,
            arrange=not lockAction.ownArrange and E.Setup and module or nil,visible=lockAction.visible,
            tooltip=lockAction.tooltip or 'Move or resize the frames in this module. Lock the layout to save their positions.'})
    elseif E.Setup and (module=='playerframe' or module=='bags')then
        local bags=module=='bags'
        page.lock=addHeaderRow({type='action',label=bags and'Arrange backpack'or'Arrange unit frames',
            arrange=module,visible=bags and function()return get('bags','unified.enabled',false)end or nil,
            tooltip=bags and'Move or resize the unified backpack.'or'Move or resize the player, target and target-of-target frames.'})
    end
    if hasPreview and not schema.hidePreview then
        local row={};page.preview=row
        local control=button(page,'Preview',108,function()
            local wanted=not E.IsModulePreviewActive(module);local ok,message=E.SetModulePreview(module,wanted)
            if not ok and message then E.Print(message)end;row.refresh()
            if ok then page.previewOwned=wanted;layoutPage(page)end
        end)
        row.input=control
        page.headerActions[#page.headerActions+1]=control
        if previewOwner.CanPreview then control.field={visible=previewOwner.CanPreview}end
        row.refresh=function()
            local active=E.IsModulePreviewActive(module)
            control:SetText(active and'Stop preview'or'Preview')
            tip(control,active and('Hide '..title..' preview')or('Show '..title..' preview'))
            if not active then page.previewOwned=nil end
        end
        row.refresh()
    end
    if page.preview or module=='displays'then page:SetScript('OnHide',function()
        if page.previewOwned then
            page.previewOwned=false;E.SetModulePreview(module,false);page.preview.refresh()
        elseif module=='displays' and E.TextDisplays then E.TextDisplays.StopPreview()end
    end)end
    local sections={};for _,s in ipairs(schema.sections or{})do sections[#sections+1]=s end
    if module=='playerframe'and C.schemas and C.schemas.timers then for _,s in ipairs(C.schemas.timers.sections or{})do sections[#sections+1]=s end end
    if schema.colors then
        local s={title='Debuff type colors',fields={}};local keys={};for k in pairs(schema.colors.labels)do keys[#keys+1]=k end;table.sort(keys)
        for _,k in ipairs(keys)do s.fields[#s.fields+1]={key=schema.colors.key..'.'..k,label=schema.colors.labels[k],type='color',default=schema.colors.defaults and schema.colors.defaults[k]}end
        sections[#sections+1]=s
    end
    orderSections(module,sections)
    for _,section in ipairs(sections)do
        for _,field in ipairs(section.fields or{})do
            if field.toolbar then addHeaderRow(field,field.toolbar~='module'and(section.id or section.title)or nil)end
        end
    end
    EpochModsStormscionDB.sections=EpochModsStormscionDB.sections or{}
    for _,section in ipairs(sections)do addSchemaBlock(page,module,section,schema,hasPreview)end
    if schema.priority then
        local priority=schema.priority;local block={title='Debuff type priority',rows={}}
        block.header=sectionHeader(page,block.title)
        for slot=1,#priority.options do
            local position=slot;local row=CreateFrame('Frame',nil,page);row.layoutHeight=28;row:SetSize(340,28)
            row.label=text(row,'',2,-7,10,205);row.label:SetHeight(21)
            local function move(direction)
                local old=get(module,priority.key,priority.options);local owner=object(module)
                if owner and owner.MoveDebuffPriority then owner.MoveDebuffPriority(old[position],direction)
                else local values={};for i,v in ipairs(old)do values[i]=v end
                    local destination=math.max(1,math.min(#values,position+direction))
                    values[position],values[destination]=values[destination],values[position];changed(module,priority.key,values)
                end
                if C.RequestApply then C.RequestApply(module)end
                for _,r in ipairs(block.rows)do r.refresh()end
                local rail=page.focusRail
                if rail and rail.selected==block and rail.sample then E.RenderConfigSample(rail.sample,module,block)end
            end
            row.up=iconButton(row,'Move higher in priority','up',function()move(-1)end)
            row.down=iconButton(row,'Move lower in priority','down',function()move(1)end);row.down:SetPoint('TOPRIGHT',row,'TOPRIGHT',-2,-1)
            row.up:SetPoint('RIGHT',row.down,'LEFT',-ACTION_GAP,0)
            row.refresh=function()
                local values=get(module,priority.key,priority.options);row.label:SetText(position..': '..tostring(values[position]))
                if position==1 then row.up:Disable()else row.up:Enable()end
                if position==#values then row.down:Disable()else row.down:Enable()end
            end
            row.refresh();block.rows[#block.rows+1]=row
        end
        page.blocks[#page.blocks+1]=block;page.priority=block
        orderSections(module,page.blocks)
    end
    if #actions>0 then
        local block={title=module=='bags'and'Bag organization'or'Positioning',rows={},positioning=true}
        block.header=sectionHeader(page,block.title)
        for _,a in ipairs(actions)do block.rows[#block.rows+1]=makeControl(page,module,{type='action',label=a.label,method=a.method or a.action,visible=a.visible})end
        page.blocks[#page.blocks+1]=block
    end
    local ordered={}
    for _,block in ipairs(page.blocks)do if block.positioning then ordered[#ordered+1]=block end end
    for _,block in ipairs(page.blocks)do if not block.positioning then ordered[#ordered+1]=block end end
    page.blocks=ordered
    if module=='resources'and E.CreateResourceLayoutEditor then page.resourceEditor=E.CreateResourceLayoutEditor(page)end
    page.refresh=function()
        if page.preview then
            if not schema.noMaster and not E.ModuleEnabled(module)and E.IsModulePreviewActive(module)then E.SetModulePreview(module,false);page.previewOwned=false end
            page.preview.refresh()
        end
        local active=not page.hasMaster or E.ModuleEnabled(module)
        if page.hasMaster then master:SetChecked(active)end
        if active or module=='stormbar' then
            for _,row in ipairs(page.controls)do row.refresh()end
        elseif module=='resources'and E.RefreshResourceDetails then
            E.RefreshResourceDetails()
        end
        layoutPage(page)
        if active and page.pendingInspector and page:IsShown()then
            local open=page.pendingInspector;page.pendingInspector=nil
            if page.searchPrerequisite then page.searchPrerequisite:Hide()end
            open()
        end
    end
    layoutPage(page)
end
-- New independent bars can be created after the module page was built.
-- Register only their lazy search metadata; never rebuild existing controls.
function E.AddResourceSearchSection(section)
    local f=E.configWindow;local page=f and f.pages[6]
    if not page or not page.built or not page.blocks or not section then return end
    local id=section.id or section.title
    if E.ConfigSearch then E.ConfigSearch.Invalidate()end
    for _,block in ipairs(page.blocks)do if block.id==id then
        block.retired=nil;block.fields=section.fields
        return block
    end end
    local searchSection={};for k,v in pairs(section)do searchSection[k]=v end;searchSection.editorOnly=true
    local block=addSchemaBlock(page,'resources',searchSection,C.schemas.resources or{},page.preview~=nil)
    block.header:Hide()
    return block
end
function E.RemoveResourceSearchSection(id)
    local f=E.configWindow;local page=f and f.pages[6]
    if not page or not page.blocks then return end
    if E.ConfigSearch then E.ConfigSearch.Invalidate()end
    for _,block in ipairs(page.blocks)do if block.id==id then
        block.retired=true;block.header:Hide();for _,row in ipairs(block.rows)do row:Hide()end
        return block
    end end
end
-- Shared original-client widgets for the lazy Resources layout/details UI.
E.ResourceConfigUI={Text=text,Divider=divider,Button=button,IconButton=iconButton,ActionWidth=ACTION_WIDTH,ActionHeight=ACTION_HEIGHT,Dropdown=dropdown,Check=checkButton,TypeGlyph=typeGlyph,SpellSearchButton=spellSearchButton,Font=font,Field=makeControl,Get=get,Set=changed,Tip=tip,EditBox=editBox,OpenColor=openColor,ColorSwatch=colorSwatch,LayoutPage=layoutPage,PairControls=pairControls,LayoutControlRows=layoutControlRows,PlaceSectionResets=placeSectionResets}
E.ResourceConfigUI.FieldValue=fieldValue
E.ResourceConfigUI.SetToggle=setToggle

-- One reusable editor for the native bars, utility menu, and bag buttons.
do
local E=EpochModsStormscion
local I,U=E.Interface,E.ResourceConfigUI
if not I or not U then return end

local WIDTH=356
local editor

local function selection()
    if InCombatLockdown() or not E.ModuleEnabled('actionBars') or not U.Get('interface','actionLayout.enabled',false) then return end
    return I.SelectedActionBar()
end

local function fieldVisible(field)
    if field.visible and not field.visible() then return false end
    local rule=field.visibleWhen
    if not rule then return true end
    local value=U.Get('interface',rule.key)
    if rule.notEquals~=nil then return value~=rule.notEquals end
    return value==rule.equals
end

function I.ApplyActionBarEditorScale()
    if editor and not editor.arrangementMoving then editor:SetScale(E.GetConfigScale()) end
end

function I.CloseActionBarEditor()
    if editor then editor:Hide() end
end

function I.RefreshActionBarEditor()
    if not editor or not editor:IsShown() then return end
    local id,label=selection()
    if not id then editor:Hide();return end
    if id~=editor.barID then
        E.HideChoiceMenu()
        E.HideConfigTooltip(editor)
        editor.barID=id
    end
    editor.title:SetText(label)
    local y=-37
    for _,field in ipairs(I.ActionBarEditorFields) do
        local row=editor.rows[field]
        if fieldVisible(field) then
            if not row then
                row=U.Field(editor,'interface',field)
                editor.rows[field]=row
            end
            row:ClearAllPoints()
            if row.sectionReset then
                row:SetPoint('TOPRIGHT',editor,'TOPRIGHT',-34,-6)
            else
                row:SetPoint('TOPLEFT',editor,'TOPLEFT',8,y)
                y=y-row.layoutHeight
            end
            row.refresh()
            row:Show()
        elseif row then row:Hide() end
    end
    editor:SetHeight(-y+8)
end

local function build()
    local w=CreateFrame('Frame','StormUIActionBarEditor',UIParent)
    editor=w
    w.controls,w.rows={},{}
    w.refresh=I.RefreshActionBarEditor
    w.uiPopupBounds=true
    w:SetFrameStrata('FULLSCREEN_DIALOG')
    w:SetWidth(WIDTH)
    E.CPA.SetArrangementPanelAppearance(w)
    E.CPA.ConfigureArrangementPanel(w,{onMoved=I.ApplyActionBarEditorScale})
    w.title=U.Text(w,'',12,-7,16)
    w.title:SetHeight(23)
    w.title:SetTextColor(1,.86,.56,1)
    if w.title.SetWordWrap then w.title:SetWordWrap(false)end
    U.Divider(w,'TOP',-33,8,.72)
    w.openSettings=E.ConfigReturnButton(w,function()return 'actionBars','action_layout'end)
    w.openSettings:SetPoint('TOPRIGHT',w,'TOPRIGHT',-65,-7)
    w.title:SetWidth(WIDTH-12-65-w.openSettings:GetWidth()-6)
    w:Hide()
    return w
end

function I.OpenActionBarEditor(anchor)
    if not selection() or not I.ActionBarEditorFields then return end
    local w=editor or build()
    local main=E.configWindow
    local foreground=main and (main.content or main):GetFrameLevel() or 0
    w:SetFrameLevel(math.max(46,foreground+40))
    I.ApplyActionBarEditorScale()
    E.CPA.ShowArrangementPanel(w,anchor)
    I.RefreshActionBarEditor()
    if not w.userPlaced then
        if anchor and anchor:IsShown() then
            E.PlaceConfigPopup(w,anchor,WIDTH,w:GetHeight())
        else
            w:ClearAllPoints()
            w:SetPoint('CENTER')
        end
    end
    return w
end
end

do
local E=EpochModsStormscion
local M,U=E.GearRack or E.ItemRackIntegration,E.ResourceConfigUI
if not M or not U then return end

local WIDTH=356
local editor

function M.ScaleTrinketEditor()
 if editor and not editor.arrangementMoving then editor:SetScale(E.GetConfigScale())end
end

function M.CloseTrinketEditor()
 if editor then editor:Hide()end
end

function M.RefreshTrinketEditor()
 if not editor or not editor:IsShown()then return end
 for _,row in ipairs(editor.rows)do row.refresh()end
 local pitch=36+U.Get('itemrack','swapSpacing',4)
 local scale=M.GetOption('swapScale')/100*.72
 for i,icon in ipairs(editor.icons)do
  icon:SetSize(36*scale,36*scale)
  icon:ClearAllPoints()
  icon:SetPoint('BOTTOM',editor,'BOTTOM',(i-2)*pitch*scale,12+36*(1.44-scale)/2)
 end
end

local function build()
 local frame=CreateFrame('Frame','StormUITrinketEditor',UIParent)
 editor=frame
 frame.controls,frame.rows={},{}
 frame.refresh=M.RefreshTrinketEditor
 frame.uiPopupBounds=true
 frame:SetFrameStrata('FULLSCREEN_DIALOG')
 frame:SetWidth(WIDTH)
 E.CPA.SetPanelAppearance(frame,'window')
 E.CPA.ConfigureArrangementPanel(frame,{onMoved=M.ScaleTrinketEditor})
 local title=U.Text(frame,'Gear Rack trinkets',12,-7,14)
 title:SetHeight(23);title:SetTextColor(1,.86,.56,1)
 if title.SetWordWrap then title:SetWordWrap(false)end
 local link=E.ConfigReturnButton(frame,function()return 'itemrack','trinket_mode'end,86)
 link:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-29,-7)
 local lock=U.Button(frame,'Lock layout',79,function()
  local ok,message=M.Unlock(false)
  if not ok and message then E.Print(message)end
 end)
 lock:SetPoint('RIGHT',link,'LEFT',-4,0)
 title:SetWidth(WIDTH-12-29-link:GetWidth()-4-lock:GetWidth()-6)
 U.Divider(frame,'TOP',-33,8,.72)
 local y=-38
 for _,field in ipairs(M.TrinketEditorFields)do
  local row=U.Field(frame,'itemrack',field)
  row:SetPoint('TOPLEFT',frame,'TOPLEFT',8,y)
  y=y-row.layoutHeight
  frame.rows[#frame.rows+1]=row
 end
 U.Divider(frame,'TOP',y-3,8,.5)
 local preview=U.Text(frame,'Swap menu preview',12,y-9,10,155)
 preview:SetHeight(15)
 frame:SetHeight(-y+91)
 frame.icons={}
 for i,texture in ipairs({'INV_Jewelry_Talisman_08','INV_Jewelry_TrinketPVP_01','INV_Jewelry_Talisman_07'})do
  local icon=frame:CreateTexture(nil,'ARTWORK')
  icon:SetTexture([[Interface\Icons\]]..texture)
  icon:SetTexCoord(.08,.92,.08,.92)
  frame.icons[i]=icon
 end
 frame:Hide()
 return frame
end

function M.OpenTrinketEditor(anchor)
 if InCombatLockdown()or not M.IsUnlocked()then return end
 if E.SelectLayoutMover then E.SelectLayoutMover(anchor)end
 local frame=editor or build()
 frame:SetFrameLevel(58)
 M.ScaleTrinketEditor()
 E.CPA.ShowArrangementPanel(frame,anchor)
 M.RefreshTrinketEditor()
 if not frame.userPlaced then E.PlaceConfigPopup(frame,anchor,WIDTH,frame:GetHeight())end
 return frame
end
end

-- In-panel examples use their own regions and read settings only.
do
local E=EpochModsStormscion
local U=E.ResourceConfigUI
local white=[[Interface\Buttons\WHITE8X8]]
local status=[[Interface\TargetingFrame\UI-StatusBar]]
local art=[[Interface\Icons\]]
local colors={
 gold={1,.79,.35},ink={.93,.92,.88},muted={.66,.71,.75},back={.065,.075,.083},
 blue={.28,.59,.95},green={.32,.82,.33},red={.83,.23,.19},purple={.65,.38,.91},
}
local function clamp(value,lo,hi,fallback)return math.max(lo,math.min(hi,tonumber(value)or fallback))end
local function rgba(value,fallback)
 if type(value)=='table'then
  local r,g,b=value.r or value[1],value.g or value[2],value.b or value[3]
  if r and g and b then return {r,g,b,value.a or value[4]or 1}end
 end
 return fallback
end
local function place(region,frame,x,y,w,h)
 region:ClearAllPoints();region:SetPoint('TOPLEFT',frame,'TOPLEFT',x,-y);region:SetWidth(w);region:SetHeight(h)
end
local function paint(view,x,y,w,h,color,texture,crop,alpha,layer)
 if w<=0 or h<=0 then return end
 local index=view.textureCount+1;view.textureCount=index
 local region=view.textures[index]
 if not region then region=view:CreateTexture(nil,'ARTWORK');view.textures[index]=region end
 if region.SetDrawLayer then region:SetDrawLayer(layer or'ARTWORK')end
 region:SetTexture(texture or white)
 if crop then region:SetTexCoord(.08,.92,.08,.92)else region:SetTexCoord(0,1,0,1)end
 region:SetVertexColor(color[1],color[2],color[3],alpha or color[4]or 1)
 place(region,view,x,y,w,h);region:Show()
 return region
end
local function text(view,value,x,y,width,size,color,align,tone)
 local index=view.labelCount+1;view.labelCount=index
 local label=view.labels[index]
 if not label then label=U.Text(view.labelsHost,'',0,0,size,width);view.labels[index]=label end
 U.Font(label,size,'OUTLINE',not tone);label:SetJustifyH(align or'LEFT');label:SetJustifyV('MIDDLE')
 if tone then E.UIControls.TextTone(label,tone,color)
 else label:SetTextColor(unpack(color or colors.ink))end
 label:SetText(value or'')
 local height=tone and E.ConfigFontSize(size)or size
 place(label,view,x,y,width,height+4);label:Show()
 return label
end
local function icon(view,key,x,y,size,rim,alpha)
 paint(view,x,y,size,size,rim or{.40,.36,.30},nil,nil,alpha,'BORDER')
 paint(view,x+1,y+1,size-2,size-2,colors.back,nil,nil,alpha)
 local texture=type(key)=='number'and key or key and(key:find('\\',1,true)and key or art..key)or [[Interface\Buttons\UI-EmptySlot]]
 paint(view,x+2,y+2,size-4,size-4,colors.ink,texture,key,alpha,'OVERLAY')
end
local function bar(view,x,y,w,h,value,color,texture)
 local index=view.barCount+1;view.barCount=index
 local meter=view.bars[index]
 if not meter then
  meter=CreateFrame('StatusBar',nil,view);view.bars[index]=meter
  meter:SetMinMaxValues(0,1)
  meter:SetBackdrop({edgeFile=white,edgeSize=1})
  meter:SetBackdropBorderColor(.45,.40,.32,1)
  local track=meter:CreateTexture(nil,'BACKGROUND')
  track:SetTexture(white);track:SetVertexColor(unpack(colors.back));track:SetAllPoints(meter)
  meter.accent=meter:CreateTexture(nil,'OVERLAY')
  meter.secondary=meter:CreateTexture(nil,'OVERLAY')
 end
 place(meter,view,x,y,w,h)
 meter:SetStatusBarTexture(texture or status);meter:SetStatusBarColor(color[1],color[2],color[3],color[4]or 1)
 meter:SetValue(value);meter:SetAlpha(1);meter.accent:Hide();meter.secondary:Hide();meter:Show()
 return meter
end
local function accent(meter,x,y,w,h,color,texture,alpha,secondary)
 local region=secondary and meter.secondary or meter.accent
 place(region,meter,x,y,w,h);region:SetTexture(texture or white)
 region:SetVertexColor(color[1],color[2],color[3],alpha or 1);region:Show()
end
local function top(view,value)text(view,value,11,8,view:GetWidth()-22,10,colors.gold)end
local function foot(view,value)text(view,value,11,view:GetHeight()-21,view:GetWidth()-22,9,colors.muted)end
local function centeredIcons(view,count,size,gap)
 size=math.min(size,math.floor((view:GetWidth()-24-(count-1)*gap)/count))
 return (view:GetWidth()-count*size-(count-1)*gap)/2,size
end
local function lookup(module,view)
 local profile=view and view.savedSampleProfile
 if not profile then return function(key,fallback)return U.Get(module,key,fallback)end end
 return function(key,fallback)
  local value=profile[module]
  for part in key:gmatch('[^.]+')do
   if type(value)~='table'then return fallback end
   value=value[part]
   if value==nil then return fallback end
  end
  return value
 end
end
local bagItems={
 {'INV_Misc_Rune_01'}, {'INV_Letter_15','gold'}, {'INV_Misc_Herb_07'}, {'INV_Potion_76'},
 {'INV_Potion_54'}, {'INV_Fabric_Linen_02'}, {'INV_Wand_07','purple'}, {'INV_Sword_04','blue'},
 {'INV_Chest_Cloth_17','green'}, {'INV_Boots_05'}, {'INV_Jewelry_Ring_05','blue'}, {'INV_Shield_06','green'},
}
local function bagItem(view,index,x,y,size,borders,alpha)
 local entry=bagItems[index]
 icon(view,entry[1],x,y,size,(borders or entry[2]=='gold')and colors[entry[2]],alpha)
end
local function bags(view,section,get)
 local borders=get('equipmentQualityBorders',true)
 local id=section.id or section.title
 if id=='Sorting'or section.positioning then
  local grouped=get('groupSimilar',true)
  top(view,grouped and'Equipment group'or'Bag slot order')
  local order=get('qualityFirst',true)and grouped and{7,8,9,10}or{9,10,7,8}
  for index,key in ipairs(order)do
   local x=17+(index-1)*53
   bagItem(view,key,x,37,34,borders)
   if index<4 then text(view,'>',x+36,45,13,11,colors.gold)end
  end
  foot(view,get('sortByValue',true)and'Vendor value breaks ties within each group.'or'Order within groups follows subcategory and name.')
 elseif id=='Equipment quality borders'then
  top(view,'Equipment and quest borders')
  local names={'Uncommon','Rare','Epic','Quest'}
  local start,size=centeredIcons(view,4,view.featureZoom and 49 or 34,24)
  for index,key in ipairs({9,8,7,2})do
   local x=start+(index-1)*(size+24)
   bagItem(view,key,x,28,size,borders)
   text(view,names[index],x-9,29+size,size+18,9,(borders or key==2)and colors[bagItems[key][2]]or colors.muted,'CENTER')
  end
  foot(view,get('excludeBagBarQualityBorders',true)and'Equipped bag buttons are excluded.'or'Equipped bag buttons can receive a border.')
 elseif id=='search'then
  top(view,'Backpack search')
  local enabled=get('search.enabled',true)
  if enabled then
   paint(view,15,30,199,18,{.33,.31,.27});paint(view,16,31,197,16,colors.back)
   text(view,'mana',23,31,180,10)
  end
  for index,key in ipairs({3,5,4,9,6,1})do
   bagItem(view,key,15+(index-1)*33,enabled and 54 or 42,28,borders,enabled and key~=4 and .27 or 1)
  end
  foot(view,enabled and'Matching items stay bright.'or'Search is disabled.')
 else
  local unified=get('unified.enabled',false)
  local columns=clamp(get('unified.columns'),3,18,3)
  if columns==3 then columns=8 end
  local count=unified and columns or 8
  local size=math.min(27,math.floor((view:GetWidth()-44)/count)-2,clamp(get('unified.scale'),50,150,100)*.27)
  local pinned=get('hearthstoneCorner','topleft')
  top(view,unified and'Unified backpack'or'Separate carried bags')
  for row=0,1 do for index=1,count do
   local key=(index+row*count-1)%#bagItems+1
   if id=='Hearthstone position'then
    local corner=(row==0 and'top'or'bottom')..(index==1 and'left'or index==count and'right'or'')
    key=corner==pinned and 1 or math.max(2,key)
   end
   local x=14+(index-1)*(size+2)+(not unified and index>4 and 9 or 0)
   local y=29+row*(size+2)
   local slot=row*count+index
   if view.setupPreview and GetContainerNumSlots and GetContainerItemInfo and slot<=GetContainerNumSlots(0)then
    local texture,stack,_,quality=GetContainerItemInfo(0,slot)
    local tint=borders and quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    icon(view,texture,x,y,size,tint and {tint.r,tint.g,tint.b})
    if stack and stack>1 then text(view,tostring(stack),x,y+size-13,size-2,9,colors.ink,'RIGHT')end
   else bagItem(view,key,x,y,size,borders)end
  end end
  foot(view,unified and(columns..' columns  /  '..get('unified.scale',100)..'% scale')or'Bag affinities apply in separate windows.')
 end
end
local function resources(view,section,get)
 if section.id=='shield'then
  top(view,'Shield segment')
  if not get('shield.enabled',false)then foot(view,'Shield segment is disabled.');return end
 end
 local health=rgba(get('health.color'),colors.green)
 local cat=view.sampleScene=='cat'
 local manaTick=view.sampleScene=='manaTick'
 local power=cat and rgba(get('druidEnergy.color'),colors.gold)or rgba(get('mana.color'),colors.blue)
 local width=clamp(get('common.width'),8,60,26)
 local cast=rgba(get('lanes.castColor'),colors.gold)
 local channel=get('lanes.separateChannelColor',false)
 local manaOn=get('mana.enabled',true)
 local hpOn=get('health.enabled',true)
 local shieldOn=get('shield.enabled',false)
 local merge=shieldOn and hpOn and get('shield.displayMode',1)==2
 local shield=rgba(get('shield.color'),colors.gold)
 local right=view:GetWidth()-100
 top(view,cat and'Cat Form'or manaTick and'Mana regeneration'or view.sampleScene=='healing'and'Incoming heal'or(section.id=='lane_appearance'and(channel and'Channel color'or'Cast color')or'Resource segments'))
 local x=math.floor(view:GetWidth()*.28)
 local rounded=[[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\SegmentCurved.tga]]
 for i=0,7 do
  local curve=math.sin(i/7*math.pi)*10
  local y=28+i*7
  if manaOn then paint(view,x-curve,y,width,6,power,rounded,nil,i>1 and 1 or .27)end
  if hpOn then
   local incoming=view.sampleScene=='healing'and i<2
   paint(view,right+curve,y,width,6,health,rounded,nil,incoming and .58 or (i>0 and 1 or .27))
  end
  if shieldOn and i>=3 then
   if merge then
    local shell=math.max(1,6*clamp(get('shield.shellThickness'),5,50,15)/100)
    paint(view,right+curve,y,width,shell,shield,rounded,nil,nil,'OVERLAY')
   else
    local anchor=get('shield.attach',1)==2 and x-width-26 or right-width-18
    paint(view,anchor+(anchor<x and-curve or curve),y,width,6,shield,rounded)
   end
  end
 end
 if get('lanes.enabled',true)and get('lanes.timerDisplayMode','all')~='off'then
  paint(view,x-23,30,clamp(get('lanes.castWidth'),3,20,8)*.75,49,channel and rgba(get('lanes.channelColor'),colors.blue)or cast)
  paint(view,right+width+15,38,2,41,rgba(get('lanes.hotColor'),colors.green))
 end
 if get('common.textEnabled',true)then
  local mode=get('readoutFormat',2)
  for i,kind in ipairs({'mana','health'})do
   if get(kind..'.enabled',true)then
    local at=i==1 and x or right;local color=i==1 and power or health
    local value=get('common.abbreviated',true)and(i==1 and'2.9k'or'2.1k')or(i==1 and'2900'or'2100')
    if cat and i==1 then value='68' end
    local percent=i==1 and(cat and'68%'or'58%')or'72%'
    text(view,mode==3 and percent or value,at-5,83,58,10,color)
    if mode==5 then text(view,percent,at-5,97,58,9,colors.ink)end
   end
  end
 end
 if cat or manaTick then
  local lanes=E.Resources and E.Resources.TimerLanes
  if lanes and lanes.PaintTickerFill then
   local ticker=view.tickerSample
   if not ticker then ticker=CreateFrame('Frame',nil,view);view.tickerSample=ticker;ticker:SetSize(40,40)end
   ticker:ClearAllPoints();ticker:SetPoint('CENTER',view,'TOPLEFT',math.floor(view:GetWidth()/2),-57)
   local phase=view.sampleClock and (view.sampleClock%2)/2 or .68
   local gain=cat and 20 or 45
   local alpha=view.sampleClock and math.max(0,1-phase/.23)or .84
   lanes.PaintTickerFill(ticker,34,phase,power[1],power[2],power[3],1,gain,alpha)
   ticker:Show()
  end
 end
end
local function hexColor(hex)
 local value=type(hex)=='string'and hex:gsub('^#','')or''
 if not value:match('^%x%x%x%x%x%x$')then return colors.gold end
 return {tonumber(value:sub(1,2),16)/255,tonumber(value:sub(3,4),16)/255,tonumber(value:sub(5,6),16)/255}
end
local function nameplates(view,section,get)
 local title=section.title
 local aura=title:lower():find('aura')or title=='Buffs'or title=='Debuffs'
 local hover=title=='Name color on hover'
 local casting=view.sampleScene=='casting'
 local width=100+clamp(get('npScalePercent'),20,150,57.5)*.9
 local x=math.floor((view:GetWidth()-width)/2)
 local size=clamp(get('npNameSizePercent'),25,100,67)*.12+5
 if hover and get('npNameHoverFull',true)then size=17 end
 top(view,casting and'Enemy casting'or hover and'Hovered nameplate'or aura and'Enemy aura positions'or'Enemy nameplate')
 text(view,'Jungle Stalker',x,65-size,width,size,hover and get('npNameHoverColorEnabled',true)and hexColor(get('npNameHoverColor'))or colors.ink,'CENTER')
 bar(view,x,69,width-28,12,.7,colors.red)
 paint(view,x+width-27,68,27,14,{.37,.24,.05});text(view,'41',x+width-26,68,25,10,colors.gold,'CENTER')
 if get('npAlwaysHealth',true)or(hover and get('npHoverHealth',true))then text(view,'2.1k',x,68,width-28,10,colors.ink,'CENTER')end
 if casting then
  bar(view,x,89,width-28,11,.65,colors.gold)
  text(view,'Fireball',x,86,width-28,10,colors.ink,'CENTER')
 end
 if casting or not(aura and get('npDots',true))then return end
 local iconSize=clamp(get('npIconSize'),8,23,18)
 for i,prefix in ipairs({'npDebuff','npBuff'})do
  if get(i==1 and'npDebuffs'or'npBuffs',i==1)then
   local anchor=get(prefix..'Anchor',i==1 and 1 or 2)
   local xx=anchor==3 and x-iconSize-6 or anchor==4 and x+width+6 or x+width/2-iconSize/2
   local yy=anchor==1 and 23 or anchor==2 and 86 or 67
   xx=clamp(xx+clamp(get(i==1 and'npXOffset'or'npBuffXOffset'),-200,200,0)*.2,5,view:GetWidth()-iconSize-5,xx)
   yy=clamp(yy-clamp(get(i==1 and'npYOffset'or'npBuffYOffset'),-200,200,0)*.2,21,view:GetHeight()-iconSize-6,yy)
   icon(view,i==1 and'Spell_Shadow_ShadowWordPain'or'Spell_Holy_PowerWordShield',xx,yy,iconSize,i==1 and colors.red or colors.blue)
  end
 end
end
local function units(view,section,get)
 local id=section.title
 if id=='Blizzard cast bar'then
  top(view,'Blizzard player cast bar')
  local visibility=E.Resources and E.Resources.NativeCastVisibility
  local native=CastingBarFrame or PlayerCastingBarFrame
  if native and visibility and visibility.IsHiding(native)then
   foot(view,'Hidden by Storm UI.');return
  end
  local custom=get('castBarAdjust',false)
  local scale=custom and clamp(get('castBarScale'),50,150,100)/100 or 1
  local w=custom and math.min(view:GetWidth()-42,clamp(get('castBarWidth'),70,260,145)*scale)or 160
  local h=custom and math.min(33,clamp(get('castBarHeight'),5,24,10)*scale)or 10
  local x=(view:GetWidth()-w)/2
  local meter=bar(view,x,57,w,h,.66,colors.gold)
  local border=custom and rgba(get('castBarBorderColor'),colors.gold)or{.45,.40,.32,1}
  meter:SetBackdropBorderColor(unpack(border))
  if not custom or not get('castBarHideSpark',false)then accent(meter,w*.66-2,-2,3,h+4,{1,.95,.72})end
  text(view,'Flash Heal',x,40,w,10,colors.ink,'CENTER')
 elseif id=='Action button range and mana'then
  top(view,'Action button corners')
  icon(view,'Spell_Holy_FlashHeal',30,34,40);icon(view,'Spell_Shadow_ShadowWordPain',82,34,40)
  local size=clamp(get('priestRangeSize'),1,100,15)*.36
  local alpha=clamp(get('priestRangeStrength'),0,100,100)/100
  if get('priestRangeTint',false)then paint(view,32,36,size,size,colors.red,nil,nil,alpha,'OVERLAY')end
  if get('priestManaTint',false)then paint(view,84,36,size,size,colors.blue,nil,nil,alpha,'OVERLAY')end
  foot(view,'Out of range  /  Insufficient mana')
 else
  local expanded=get('expandedHealth',false)
  local texture=E.PlayerFrame and E.PlayerFrame.BarTexture and E.PlayerFrame.BarTexture(nil,view.sampleCompare and get('unitBarTexture',1))
  local width=math.floor((view:GetWidth()-53)/2)-46
  top(view,id=='Visibility outside combat'and'Outside combat'or expanded and'Expanded health'or'Player and target')
  local function drawUnit(name,x,portrait,health,power,hpText,mpText,alpha,showValues,isPlayer)
   icon(view,portrait,x,43,35,colors.gold,alpha)
   local left=x+42
   text(view,name,left,30,width,10,colors.gold)
   local y=expanded and 44 or 46
   local meter=bar(view,left,y,width,expanded and 25 or 13,health,
    {isPlayer and .29 or .81,isPlayer and .72 or .24,.24,alpha},texture)
   bar(view,left,74,width,12,power,{.20,.45,.96,alpha},texture)
   if showValues then
    local font=clamp(get('priestValueFontSize'),6,15,9)
    text(view,hpText,left+4,y+(expanded and 4 or -1),width-8,font,{.93,.95,.96,alpha},'RIGHT')
    text(view,mpText,left+4,72,width-8,math.min(font,11),{.93,.95,.96,alpha},'RIGHT')
   end
   if isPlayer and id=='Health and power bars'and get('playerCombatGlow',false)then
    accent(meter,0,-2,width,2,colors.red)
   end
  end
  local outside=id=='Visibility outside combat'and clamp(get('unitFadeOpacity'),0,100,35)/100 or 1
  local pArt=get('playerClassPortrait',false)and'Spell_Holy_InnerFire'or'INV_Misc_Head_Human_02'
  if id=='Five-second rule'and get('priestFiveSecond',true)then pArt='Spell_Frost_Stun'end
  local tArt=get('targetClassPortrait',false)and'Ability_BackStab'or'Ability_Hunter_Pet_Cat'
  drawUnit('Player',17,pArt,.79,.61,'2.1k','2.9k',get('playerFadeOutOfCombat',false)and outside or 1,get('priestPlayerValues',true),true)
  drawUnit('Target',math.floor(view:GetWidth()/2)+4,tArt,.66,.45,'1.8k','980',get('targetFadeOutOfCombat',false)and outside or 1,get('priestTargetValues',true))
 end
end
local auraArt={'Spell_Holy_PowerWordShield','Spell_Holy_Renew','Spell_Holy_Devotion','Spell_Shadow_ShadowWordPain','Spell_Nature_NullifyPoison'}
local debuffTypes={'magic','disease','curse','poison','other'}
local debuffLabels={magic='Magic',disease='Disease',curse='Curse',poison='Poison',other='Other'}
local debuffArt={magic='Spell_Frost_FrostBolt02',disease='Spell_Nature_NullifyDisease',curse='Spell_Shadow_CurseOfTounges',
 poison='Spell_Nature_CorrosiveBreath',other='Ability_Gouge'}
local function debuffExample(view,section,get)
 local order=section.title=='Debuff type priority'and get('debuffPriorityOrder',debuffTypes)or debuffTypes
 local defaults=E.CPA.schemas.auras and E.CPA.schemas.auras.colors
 defaults=defaults and defaults.defaults
 local start,size=centeredIcons(view,#debuffTypes,54,24)
 for i=1,#debuffTypes do
  local key=order[i]or debuffTypes[i]
  local tint=rgba(get('debuffColors.'..key),rgba(defaults and defaults[key],colors.blue))
  local x=start+(i-1)*(size+24)
  paint(view,x-7,16,size+14,68,tint,nil,nil,.36,'BACKGROUND')
  icon(view,debuffArt[key],x,23,size,tint)
  text(view,debuffLabels[key],x-7,87,size+14,10,tint,'CENTER')
 end
end
local function auras(view,section,get)
 local title=section.title
 local debuff=title=='Debuffs'or title=='Debuff backdrop'or title=='Debuff type colors'
 local kind=debuff and'Debuff'or'Buff';local prefix=kind:lower()
 local native=title=='Blizzard aura frames'
 local enabled=native and not get('hideBlizzard'..kind..'s',false)or not native and get('showCPA'..kind..'s',true)
 local tracker=section.id=='tracker_missing'and'missing'or section.id=='tracker_procs'and'procs'
  or section.id=='tracker_priorityDebuffs'and'priorityDebuffs'or section.id=='tracker_cooldowns'and'cooldowns'
 local trackerKey=tracker and('trackers.'..tracker..'.')
 if tracker then enabled=get(trackerKey..'enabled',true)end
 top(view,tracker and title or debuff and'Debuff row'or'Buff row')
 if not enabled then foot(view,'This row is hidden.');return end
 local sizeKey=tracker and(trackerKey..'size')or(prefix..'IconSize')
 local scaleKey=tracker and(trackerKey..'scale')or(prefix..'Scale')
 local perKey=tracker and(trackerKey..'perLine')or(prefix..'IconsPerRow')
 local limitKey=tracker and(trackerKey..'limit')or(prefix..'Limit')
 local size=math.min(36,math.max(13,clamp(get(sizeKey),12,64,28)*clamp(get(scaleKey),.25,2,1)))
 local per=clamp(get(perKey),1,20,6)
 local count=clamp(get(limitKey),1,5,5)
 local entries=tracker and get(trackerKey..'items',{})
 local alpha=tracker and clamp(get(trackerKey..'opacity'),0,100,100)/100 or 1
 if tracker=='cooldowns'then alpha=alpha*.65 end
 local rows=math.ceil(count/per)
 local step=math.min(size+10,math.floor(67/rows))
 if rows>1 then size=math.min(size,step-3)end
 local start,gap=19,7
 if view.featureZoom then
  gap=clamp(get(tracker and(trackerKey..'gap')or(prefix..'Gap')),0,20,2)
  local columns=math.min(count,per)
  start,size=centeredIcons(view,columns,math.min(63,math.floor(78/rows)-10),gap)
  step=size+10
 end
 if title=='Debuff backdrop'and get('priestDebuffBackground',false)then
  paint(view,14,22,view:GetWidth()-28,75,rgba(get('debuffColors.magic'),colors.blue),nil,nil,clamp(get('debuffBackgroundOpacity'),0,100,50)/100)
 end
 for i=1,count do
  local x=start+((i-1)%per)*(size+gap);local y=29+math.floor((i-1)/per)*step
  local entry=entries and entries[i]
  local texture=entry and GetSpellInfo and select(3,GetSpellInfo(entry.id))
  icon(view,texture or auraArt[debuff and((i+2)%#auraArt+1)or i],x,y,size,debuff and rgba(get('debuffColors.magic'),colors.blue)or colors.gold,alpha)
  if not tracker and not get('hide'..kind..'Swipe',false)and size>=20 then paint(view,x+3,y+3,size*.46,size-6,colors.back,nil,nil,.49,'OVERLAY')end
  local countdown=get('countdownDisplay',2)
  local showTime=tracker and get(trackerKey..'showDuration',false)
   or not tracker and (countdown<=2 or countdown<=4 and debuff)
  if showTime and size>=20 then
   local below=not tracker and (countdown==2 or countdown==4)
   text(view,i==1 and'12s'or'2m',x,y+(below and size or size-11),size,8,colors.gold,'CENTER')
  end
 end
end
local function healing(view,section)
 local shared=lookup('healing',view)
 local unit=lookup('playerframe',view);local hud=lookup('resources',view);local groupSettings=lookup('groupFrames',view)
 local function sharedPalette(kind)
  local tint=rgba(shared(kind..'Color'),kind=='hot'and{.3,1,.4}or{.1,1,.2})
  return tint,clamp(shared('opacity'),0,100,35)/100
 end
 local function resourcePalette(kind)
  local health=rgba(hud('health.color'),{.1,1,.2})
  local tint=kind=='hot'and rgba(hud('lanes.hotColor'),{.3,1,.4})or health
  return tint,clamp(hud('healPredictionOpacity'),0,100,35)/100*(health[4]or 1)
 end
 local function nativePalette(kind)
  if not view.savedSampleProfile and E.NativeHealPrediction and E.NativeHealPrediction.Palette then
   return E.NativeHealPrediction.Palette(kind)
  end
  if unit('nativeHealPrediction.sharedStyle',false)then return sharedPalette(kind)end
  if unit('nativeHealPrediction.matchResources',false)then return resourcePalette(kind)end
  return rgba(unit('nativeHealPrediction.'..kind..'Color'),{.1,1,.2}),clamp(unit('nativeHealPrediction.opacity'),0,100,30)/100
 end
 local function shieldPalette()
  local tint=unit('priestAbsorbSchoolColor',true)and colors.gold or rgba(unit('priestAbsorbColor'),colors.gold)
  local texture=E.PlayerFrame and E.PlayerFrame.ShieldFillTexture and E.PlayerFrame.ShieldFillTexture()
  return tint,clamp(unit('priestAbsorbOpacity'),0,100,70)/100,texture
 end
 local function hotAccent(meter,x,width,height,tint,alpha)
  local inset=math.floor(height/4)
  accent(meter,x,inset,width,height-2*inset,tint,status,alpha,true)
 end
 if section.title=='Healing / Absorbs'then
  top(view,'Health overlays')
  local heal=unit('nativeHealPrediction.enabled',true)
  local width=math.min(view.featureZoom and view:GetWidth()or 254,view:GetWidth()-138)
  local rows={
   {'Direct heal',heal and unit('nativeHealPrediction.direct',true),'direct'},
   {'Healing over time',heal and unit('nativeHealPrediction.hots',true),'hot'},
   {'Absorb shield',unit('priestAbsorbPlayer',true),'shield'},
  }
  for i,row in ipairs(rows)do
   local y=29+(i-1)*25
   text(view,row[1],13,y,106,10,row[2]and colors.ink or colors.muted)
   local meter=bar(view,122,y,width,14,.54,colors.green)
   if row[2]then
    local tint,alpha,texture
    if row[3]=='shield'then tint,alpha,texture=shieldPalette()else tint,alpha=nativePalette(row[3])end
    if row[3]=='hot'then hotAccent(meter,width*.54,width*.15,14,tint,alpha)
    else accent(meter,width*.54,0,width*.29,14,tint,texture,alpha)end
   else text(view,'Off',124,y,50,9,colors.muted)end
  end
  return
 end
 local shield=section.title=='Unit frame shields'
 local resource=section.title=='Resources healing'
 local group=section.title=='Group frame healing'
 local sharedAppearance=section.title=='Shared healing appearance'
 local enabled,palette
 if shield then enabled,palette=unit('priestAbsorbPlayer',true),shieldPalette
 elseif resource then
  enabled=hud('healPrediction',true)
  palette=hud('healPredictionSharedStyle',false)and sharedPalette or resourcePalette
 elseif group then
  enabled=groupSettings('showHeals',true)
  if groupSettings('healSharedStyle',false)then palette=sharedPalette
  else palette=function()return rgba(groupSettings('healColor'),{.30,1,.43}),clamp(groupSettings('healOpacity'),0,100,43)/100 end end
 elseif sharedAppearance then enabled,palette=true,sharedPalette
 else enabled,palette=unit('nativeHealPrediction.enabled',true),nativePalette end
 top(view,shield and'Active shield'or'Incoming healing')
 local width=math.min(view:GetWidth()-40,view.featureZoom and view:GetWidth()or 260)
 local height=view.featureZoom and 31 or 21
 local meter=bar(view,20,46,width,height,.56,colors.green)
 local direct=enabled and (shield or resource or group or sharedAppearance or unit('nativeHealPrediction.direct',true))
 local hot=enabled and not(shield or resource or group)and(sharedAppearance or unit('nativeHealPrediction.hots',true))
 local offset=width*.56
 local legendY=46+height+6
 if direct then
  local tint,alpha,texture=palette('direct')
  local size=width*(hot and .17 or .24)
  accent(meter,offset,0,size,height,tint,texture,alpha)
  offset=offset+size
  if not shield then
   paint(view,20,legendY+3,11,10,tint,nil,nil,alpha)
   text(view,'Direct heal',36,legendY,67,9)
  end
 end
 if hot then
  local tint,alpha=palette('hot')
  hotAccent(meter,offset,width*.12,height,tint,alpha)
  local x=direct and 108 or 20
  paint(view,x,legendY+5,11,6,tint,status,nil,alpha)
  text(view,'Healing over time',x+16,legendY,103,9)
 end
 text(view,'56%',20,46+(height-16)/2,width*.53,12,colors.ink,'CENTER')
 if shield and enabled then foot(view,'Shield extends from current health.')
 elseif not(direct or hot)then foot(view,'This overlay is disabled.')end
end
-- Use the same 64-phase atlas as the nameplate renderer. A frozen sample
-- never starts a native cooldown timer and playback uses the sample clock.
local swipeAtlas=[[Interface\AddOns\EpochModsStormscion\Media\NameplateSwipe.blp]]
local function cooldowns(view,section,get)
 local expiring=view.sampleScene=='expiry';local combat=view.sampleScene=='combat'
 top(view,expiring and'Near expiry'or combat and'In combat'or'Active cooldowns')
 local D=E.Cooldowns
 local palette={colorByExpiry=get('colorByExpiry',true),
  soonColor=rgba(get('soonColor'),colors.red),shortColor=rgba(get('shortColor'),colors.gold),
  longColor=rgba(get('longColor'),colors.ink)}
 local size=clamp(get('textSize'),6,22,18)
 local start,edge=centeredIcons(view,3,view.featureZoom and 63 or 42,22)
 if view.featureZoom then size=size*1.25 end
 local scope=section.id and section.id:match('^timer_(.+)')
 local playerAura=scope=='playerAuras'or scope=='playerBuffs'or scope=='playerDebuffs'
 local policyScope=scope=='playerAuras'and'playerBuffs'or scope
 local policy
 if policyScope and D and D.ConfiguredPolicy then
  local snapshot=view.savedSampleProfile
  local config
  if snapshot then config=snapshot.cooldowns else config=E.Settings('cooldowns')end
  policy=D.ConfiguredPolicy(policyScope,config)
 end
 local opacity=policy and(policy.swipe and policy.alpha or 0)or(get('swipe',true)and clamp(get('swipeOpacity'),0,100,60)/100 or 0)
 local showText=get('text',true);if policy then showText=policy.text or policy.combatText and combat end
 local aura=lookup('auras',view)
 local below=false
 if playerAura then
  local display=aura('countdownDisplay',2)
  below=display==2 or display==4
  showText=display<=2 or display<=4 and combat
  local prefix=scope=='playerDebuffs'and'debuff'or'buff'
  size=aura(prefix..'TimerSize',prefix=='buff'and 18 or 12)*.75
  if prefix=='buff'and (tonumber(aura('buffIconSize'))or 24)*(tonumber(aura('buffScale'))or 1)<=24 then opacity=0 end
 elseif scope=='procTracker'or scope=='spellTracker'then
  showText=aura(scope=='procTracker'and'trackers.procs.showDuration'or'trackers.cooldowns.showDuration',scope=='spellTracker')
  opacity=0
 end
 local elapsed=view.sampleClock or 0
 local pulse=E.PlayerAuras and E.PlayerAuras.ExpiryPulseAlpha
 local warning=policy and policy.flash and policy.warning or 0
 if section.id=='cooldown_swipes' and get('flash',true)then warning=clamp(get('warning'),1,100,30)/100 end
 local durations={6,40,120}
 local sampleSeconds=expiring and{2.4,3.7,4.8}or{2.4,18,90}
 for i=1,3 do
  local x=start+(i-1)*(edge+22)
  local remaining=math.max(0,sampleSeconds[i]-elapsed)
  local alpha=pulse and remaining>0 and remaining<=durations[i]*warning and pulse(elapsed)or 1
  icon(view,auraArt[i],x,30,edge,nil,alpha)
  if opacity>0 and remaining>0 then
   local phase=math.min(63,math.floor((1-remaining/durations[i])*64))
   local u,v=(phase%8)*32,math.floor(phase/8)*32
   local shade=paint(view,x+2,32,edge-4,edge-4,{0,0,0},swipeAtlas,nil,opacity*alpha,'OVERLAY')
   shade:SetTexCoord((u+.5)/256,(u+31.5)/256,(v+.5)/256,(v+31.5)/256)
  end
  if showText and remaining>0 then
   local value
   if remaining<3 and get('decimals',true)then value=('%.1f'):format(remaining)
   else
    local seconds=math.ceil(remaining)
    if get('format',1)==2 and seconds>=10 then value=('%d:%02d'):format(math.floor(seconds/60),seconds%60)
    elseif seconds>=60 then value=math.ceil(seconds/60)..'m'
    elseif seconds>=10 then value=seconds..'s'
    else value=tostring(seconds)end
   end
   local color=D and D.CountdownColor and D.CountdownColor(remaining,palette)or colors.ink
   text(view,value,x,below and(31+edge)or 30+(edge-size-4)/2,edge,size,color,'CENTER')
  end
 end
end
local function alerts(view,section,get)
 local title=section.title
 if title=='Loss of Control'or section.id=='control_categories'then
  top(view,'Loss of Control')
  if not get('loc.enabled',true)or get('loc.displayTypeByKind.STUN',2)==0 then foot(view,'The stun example is hidden.');return end
  local size=clamp(42*clamp(get('loc.frameScale'),.25,2,1),28,54,42)
  if get('loc.showBackground',false)then paint(view,17,28,218,60,{.16,.045,.049})end
  if get('loc.showRedLines',false)then
   paint(view,17,28,218,1,colors.red);paint(view,17,88,218,1,colors.red)
  end
  icon(view,'Ability_Gouge',27,58-size/2,size,colors.red)
  local time=get('loc.timerDecimal',false)and'3.4'or'3'
  if get('loc.showStatusText',true)then text(view,'Stunned  '..time..'s',37+size,49,146,12,colors.gold)
  else text(view,time,27,51,size,13,colors.ink,'CENTER')end
 else
  local low=title=='Low resource and potion cooldown'
  local value=low and get('low.message','OOM pot CD')or title=='Outgoing interrupts'and get('outgoing.message','Interrupted {enemy}: {interrupted}')or get('announcements.message','I am {type}{timer}')
  local example=tostring(value):gsub('{%s*(%w+)%s*}',{type='stunned',timer=get('announcements.timer',true)and' (3s)'or'',enemy='Jungle Stalker',interrupted='Heal',ability='Kick'})
  top(view,'Chat message example')
  paint(view,12,34,view:GetWidth()-24,41,colors.back)
  text(view,example,19,42,view:GetWidth()-38,11)
  if low then
   local mana=get('low.resource',1)==1
   foot(view,'Threshold: '..(mana and get('low.manaThreshold',5)or get('low.threshold',10))..'%')
  end
 end
end
local function displays(view,section,get)
 local id=section.id
 local loot=id=='loot_progress'
 top(view,loot and'Loot and progress'or id=='text_ready'and'Ready notices'or'Combat text')
 if loot then
  local scale=clamp(get('loot.scale'),50,175,100)/100
  local backdrop=clamp(get('loot.backdrop'),0,85,12)/100
  local width=math.min(view:GetWidth()-30,math.max(156,214*scale))
  local entries={}
  local function line(texture,value,color)entries[#entries+1]={texture,value,color}end
  if get('loot.items',true)and get('loot.minValue',0)<=860 then line('INV_Sword_04','+ Knightly Sword',colors.blue)end
  if get('loot.money',true)then line([[Interface\MoneyFrame\UI-SilverIcon]],'+ 12s 5c',colors.gold)end
  if get('loot.professions',true)then line('Trade_LeatherWorking','+ Leatherworking 75',colors.green)end
  if get('loot.skills',true)then line('Ability_MeleeDamage','+ Defense 45',colors.green)end
  if get('loot.quests',true)then line('INV_Letter_15','+ Supply Order x2',colors.gold)end
  if #entries==0 then foot(view,'These loot categories are hidden.');return end
  local size=math.min(math.floor((view:GetHeight()-26)/#entries)-2,math.max(13,math.floor(19*scale+.5)))
  for i,entry in ipairs(entries)do
   local texture,value,color=unpack(entry)
   local x,y=16,23+(i-1)*(size+2)
   if backdrop>0 then paint(view,x,y,width,size,colors.back,nil,nil,backdrop)end
   icon(view,texture,x+2,y,size,color)
   text(view,value,x+size+7,y+(size-15)/2,width-size-7,11,color)
  end
 else
  local ready=id=='text_ready'
  local icons=ready or get('combat.icons',true)
  if icons then icon(view,'Spell_Holy_FlashHeal',23,34,36,colors.gold)end
  text(view,ready and'Flash Heal ready'or'-372',icons and 70 or 23,40,150,14,ready and colors.gold or colors.red)
  if not ready and get('combat.outgoing',true)then text(view,'+844',view:GetWidth()-109,63,94,14,colors.green)end
 end
end
local function combatText(view,section,get)
 top(view,'Incoming and outgoing')
 local icons=get('icons',true)
 local incoming=icons and get('areas.incoming.icons',true)
 local damage=incoming and get('areas.incoming.damageIcons',false)
 local healing=incoming and get('areas.incoming.healingIcons',false)
 local outgoing=icons and get('areas.outgoing.icons',true)and get('areas.outgoing.damageIcons',true)
 if damage then icon(view,'Ability_MeleeDamage',20,32,19,colors.red)end
 if healing then icon(view,'Spell_Holy_FlashHeal',20,58,19,colors.green)end
 if outgoing then icon(view,'Ability_MeleeDamage',view:GetWidth()-39,44,19,colors.gold)end
 local size=math.min(20,get('normalSize',17))
 text(view,'-372',damage and 45 or 20,34,90,size,colors.red)
 text(view,'+844',healing and 45 or 20,60,90,size,colors.green)
 text(view,'486',view:GetWidth()-(outgoing and 128 or 104),47,84,size,colors.gold,'RIGHT')
end
local function chat(view,section,get)
 top(view,'Chat window')
 paint(view,12,27,view:GetWidth()-24,66,colors.back)
 text(view,'[Party]',19,36,46,10,get('colors.raid',false)and colors.gold or colors.blue)
 text(view,'[Adventurer]: Ready when you are.',65,36,view:GetWidth()-78,10,get('colors.classNames',true)and colors.blue or colors.ink)
 text(view,'[Party] [Scout]: One more pull.',19,55,view:GetWidth()-38,10,colors.muted)
 if not get('layout.buttons',false)then text(view,'^',view:GetWidth()-29,69,13,10,colors.gold)end
end
local minimapAtlas=[[Interface\Minimap\UI-Minimap-Border]]
-- Goldshire's terrain tile in both 3.3.5 clients.
local minimapTerrain=[[Textures\Minimap\e63e31460d03784c923ddf09b8040232.blp]]
local mapControlRing=[[Interface\Minimap\MiniMap-TrackingBorder]]
local function minimapSample(view,get)
 local custom=get('minimapLayout.enabled',false)
 local hidden=custom and get('minimapLayout.hidden',false)
 local size=clamp(55*(custom and get('minimapLayout.scale',1)or 1),45,view:GetHeight()-41,55)
 local cx=math.floor(view:GetWidth()/2)
 local x,y=cx-size/2,23
 local api=E.Interface
 local function banner(left,top,width,height)
  local texture=paint(view,left,top,width,height,colors.ink,minimapAtlas,nil,nil,'OVERLAY')
  texture:SetTexCoord(82/256,254/256,0,28/256)
 end
 local function button(left,top,path,diameter)
  local size=diameter or 16
  local artwork=paint(view,left+2,top+2,size-4,size-4,colors.ink,path,nil,nil,'OVERLAY')
  if SetPortraitToTexture then SetPortraitToTexture(artwork,path)end
  local rim=paint(view,left,top,size,size,colors.ink,mapControlRing,nil,nil,'OVERLAY')
  rim:SetTexCoord(0,40/64,0,40/64)
 end
 local width=size+15
 banner(cx-width/2,7,width,16)
 text(view,'Elwynn Forest',cx-width/2+3,8,width-6,9,colors.gold,'CENTER')
 if hidden then
  button(cx-width/2-16,7,[[Interface\Icons\Trade_Engineering]])
  return
 end

 -- The legacy client has no texture masks for ordinary regions. Crop the tile
 -- in horizontal strips so every visible pixel stays within the ring.
 local strips=48
 for row=1,strips-2 do
  local top,bottom=row/strips,(row+1)/strips
  local fromCenter=math.max(.5-top,bottom-.5)
  local inset=.5-math.sqrt(.25-fromCenter*fromCenter)
  local tile=paint(view,x+inset*size,y+size*top,size*(1-2*inset),size/strips+.15,colors.ink,minimapTerrain)
  tile:SetTexCoord(inset,1-inset,top,bottom)
 end
 local margin=size*7/138
 local ring=paint(view,x-margin,y-margin,size+2*margin,size+2*margin,colors.ink,minimapAtlas,nil,nil,'OVERLAY')
 ring:SetTexCoord(92/256,244/256,29/256,181/256)
 paint(view,cx-4,y-3,8,8,colors.ink,[[Interface\Minimap\CompassNorthTag]],nil,nil,'OVERLAY')
 paint(view,cx-6,y+size*.48-6,12,12,colors.ink,[[Interface\Minimap\Rotating-MinimapArrow]],nil,nil,'OVERLAY')

 local clockY=y+size-1
 local clockX=cx
 local clock=paint(view,clockX-13,clockY,26,12,colors.ink,[[Interface\TimeManager\ClockBackground]],nil,nil,'OVERLAY')
 clock:SetTexCoord(1/64,52/64,1/64,25/64)
 text(view,'23:13',clockX-13,clockY,26,8,colors.ink,'CENTER')
 button(x-3,y+size-2,[[Interface\Icons\Trade_Engineering]],14)
 button(x-14,y+9,[[Interface\Minimap\Tracking\None]],16)
 if not custom or not get('minimapButtons.calendar',false)then
  button(x+size-1,y-4,[[Interface\Icons\INV_Misc_Note_01]],16)
 end
 if not custom or not get('minimapButtons.map',true)then
  button(x-17,y+27,[[Interface\Icons\INV_Misc_Map_01]],16)
 end
 if not custom or not get('minimapButtons.zoom',false)then
  local zx,zy=x+size-2,y+size-30
  paint(view,zx,zy,12,12,colors.ink,[[Interface\Minimap\UI-Minimap-ZoomInButton-Up]],nil,nil,'OVERLAY')
  paint(view,zx,zy+12,12,12,colors.ink,[[Interface\Minimap\UI-Minimap-ZoomOutButton-Up]],nil,nil,'OVERLAY')
 end
 local mode=get('groupMapPins.mode',1)
 if mode~=3 and lookup('minimapControls',view)('enabled',true) and api and api.GroupMapPinAtlas then
  local atlas=api.GroupMapPinAtlas(mode,get('groupMapPins.scale',100))
  for i,cell in ipairs({3,7,10})do
   local pin=paint(view,x+size*(.13+i*.17),y+size*(.49+(i%2)*.16),10,10,colors.ink,atlas,nil,nil,'OVERLAY')
   local col,row=cell%8,math.floor(cell/8)
   pin:SetTexCoord(col/8,(col+1)/8,row/4,(row+1)/4)
  end
 end
end
local function interface(view,section,get)
 local id=section.id or section.title
 if id=='action_layout'or id=='action_bars'then
  top(view,'Action bar outside combat')
  local barID=E.Interface and E.Interface.SelectedActionBar and E.Interface.SelectedActionBar()or 'main'
  local presentation=E.PlayerFrame and E.PlayerFrame.Presentation
  local alpha=(presentation and presentation.ActionBarOutsideCombatOpacity(barID,get)or 100)/100
  if alpha==0 then
   text(view,'Visible in combat',17,43,150,11,colors.ink)
  else
   local start,size=centeredIcons(view,#auraArt,view.featureZoom and 59 or 45,7)
   for i,key in ipairs(auraArt)do
    local button=view.setupPreview and _G['ActionButton'..i]
    local texture=button and GetActionTexture and GetActionTexture(button.action or i)
    local x=start+(i-1)*(size+7)
    icon(view,texture or key,x,31,size,colors.muted,alpha)
    local bind=button and GetBindingKey and GetBindingKey('ACTIONBUTTON'..i)
    if bind then text(view,bind,x,32,size-3,9,colors.ink,'RIGHT')end
   end
  end
 elseif id=='action_cast'then
  top(view,'Cast and channel')
  local start,size=centeredIcons(view,2,63,25)
  icon(view,'Spell_Fire_FireBolt02',start,28,size,colors.gold)
  icon(view,'Spell_Frost_FrostBolt02',start+size+25,28,size,colors.blue)
  local I=E.Interface
  if I and I.ShowActionCastSample and get('actionCast.enabled',false)then
   I.ShowActionCastSample(view,start+2,30,size-4,29,get('actionCast.direction',1)==2,view.sampleClock or 1.05)
  else foot(view,'Cast effects are off.')end
 elseif id=='experience'then
  local mode=get('experience.mode',1)
  if mode==3 then
   local preview=not view.savedSampleProfile and E.PlayerFrame and E.PlayerFrame.PreviewUI
   if preview and preview.RenderEmbedded then preview.RenderEmbedded(view,{id='experience',title='Experience display'});return end
   units(view,{title='Health and power bars'},lookup('playerframe',view))
   foot(view,'Experience on the player frame')
   return
  end
  top(view,mode==2 and'Compact experience bar'or'Blizzard experience bar')
  local color=rgba(get('experience.color'),colors.purple)
  local rested=rgba(get('experience.restedColor'),{.72,.48,.94})
  local I=E.Interface
  local xp,bonus=.58,.24
  if I and I.XPSampleProgress then xp,bonus=I.XPSampleProgress()end
  local scale=clamp(get('experience.scale'),50,160,100)/100
  local maxWidth=view:GetWidth()-34
  local width=mode==2 and math.min(maxWidth,clamp(get('experience.width'),70,1800,250)*scale)or maxWidth
  local height=mode==2 and math.min(28,clamp(get('experience.height'),3,24,9)*scale)or 12
  local x=(view:GetWidth()-width)/2
  local meter=bar(view,x,31,width,height,xp,mode==2 and color or colors.purple)
  meter:SetBackdropBorderColor(.45,.40,.32,mode==2 and 0 or 1)
  meter:SetAlpha(mode==2 and clamp(get('experience.opacity'),25,100,100)/100 or 1)
  if bonus>0 then accent(meter,width*xp,0,width*bonus,height,mode==2 and rested or colors.blue,status,.72)end
  local start,size=centeredIcons(view,#auraArt,33,6)
  for i,key in ipairs(auraArt)do icon(view,key,start+(i-1)*(size+6),66,size,colors.muted)end
 elseif id=='characterSheet'then
  top(view,'Extended character stats')
  local half=math.floor(view:GetWidth()/2)-14
  local columns={
   {{'INV_Sword_04','Attack power','826'},{'Ability_MeleeDamage','Melee crit','18.4%'},{'Spell_Holy_DevotionAura','Armor','2,184'}},
   {{'Spell_Fire_FireBolt02','Fire damage','162'},{'Spell_Frost_FrostBolt02','Frost damage','138'},{'Ability_Rogue_Sprint','Movement','100%'}},
  }
  for col,rows in ipairs(columns)do
   local x=12+(col-1)*(half+4)
   paint(view,x,25,half,78,colors.back)
   for i,row in ipairs(rows)do
    local y=30+(i-1)*23
    icon(view,row[1],x+7,y,17,colors.muted)
    text(view,row[2],x+28,y+1,half-68,9,colors.gold)
    text(view,row[3],x+half-52,y+1,44,9,colors.ink,'RIGHT')
   end
  end
 elseif id:find('^minimap')then
  minimapSample(view,get)
 elseif id:find('^tooltip')then
  top(view,'Unit tooltip')
  local width=math.min(view:GetWidth()-58,185*clamp(get('tooltipStyle.scale'),.5,2,1))
  local showID=E.ShowTooltipIDs and E.ShowTooltipIDs()
  local height=showID and 70 or 56
  local mode=get('tooltipAnchor.mode',1)
  local follows=get('tooltipAnchor.follow',false)
  local x,y=17,27
  local cx,cy
  if follows or mode==3 or mode==4 then
   local corner=follows and get('tooltipAnchor.corner',1)or 1
   local dx,dy=get(follows and'tooltipAnchor.followX'or'tooltipAnchor.cursorX',14),
    -get(follows and'tooltipAnchor.followY'or'tooltipAnchor.cursorY',-12)
   dx=clamp(dx,-72,72,14)*.48;dy=clamp(dy,-56,56,12)*.48
   local right,bottom=corner==2 or corner==4,corner==3 or corner==4
   cx=right and view:GetWidth()-49 or 41
   cy=bottom and view:GetHeight()-23 or 30
   x=clamp(cx+dx-(right and width or 0),13,view:GetWidth()-width-13,17)
   y=clamp(cy+dy-(bottom and height or 0),23,view:GetHeight()-height-8,27)
  end
  paint(view,x,y,width,height,{.28,.28,.32});paint(view,x+1,y+1,width-2,height-2,colors.back)
  text(view,'Ratchet Bruiser',x+7,y+5,width-14,11,colors.gold);text(view,'Level 57 Humanoid',x+7,y+21,width-14,10)
  if showID then text(view,'NPC ID: 9524',x+7,y+37,width-14,10,colors.ink)end
  if not get('tooltipStyle.hideHealth',false)then bar(view,x+8,y+height-11,width-17,4,1,colors.green)end
  if cx then paint(view,cx,cy,21,21,colors.ink,[[Interface\Cursor\Point]],nil,nil,'OVERLAY')end
 end
end
local function general(view,section)
 local group=section.title
 local width=view:GetWidth()
 if group=='Profiles'then
  local p=E.Profiles
  local settings=p and p.SetupValues()or{}
  local selected=settings._stormSetup and settings._stormSetup.preset
  top(view,'Setup choices')
  for i,option in ipairs(E.Setup and E.Setup.presets or{})do
   local w=math.floor((width-52)/3)
   local x=12+(i-1)*(w+14)
   local active=selected==option.id
   paint(view,x,29,w,39,active and{.18,.27,.33}or colors.back)
   icon(view,option.icon,x+6,36,24,active and colors.gold or nil)
   text(view,option.name,x+37,32,w-45,12,active and colors.gold or colors.ink)
   text(view,option.summary,x+37,49,w-45,9,colors.muted)
  end
 elseif group=='Readability'then
  E.UIControls.ThemeBackdrop(view,{.64,.64,.67,1},{.52,.56,.59,.9})
  text(view,E.GetConfigFont().label,12,8,width-24,10,colors.gold,nil,'accent')
  text(view,'Aa Bb Cc  0123456789',12,27,width-24,19,colors.ink,nil,'ink')
  text(view,'Health   Mana   Experience',12,59,width-24,10,colors.muted,nil,'muted')
 end
end
local function questing(view,section)
 local get=lookup('questing',view)
 local loader=E.QuestingLoader
 if not loader then return end
 local on=get('enabled',false)
 local width=view:GetWidth()
 local prefs={}
 for _,key in ipairs({'mapClustering','zoneClustering','miniClustering','mapOffers','starters','miniOffers',
    'mapScaleOverride','worldPinScale','miniPinScale'})do prefs[key]=get(key)end
 local function draw(which,left,mapWidth,legend)
  local mini=which=='minimap'
  local visible=on and get(mini and'minimap'or'worldMap',true)
  text(view,mini and'Minimap'or'Zone map',left,8,mapWidth,10,colors.gold)
  local backdrop=paint(view,left,23,mapWidth,78,colors.ink,[[Interface\WorldMap\Elwynn\Elwynn6]],false,visible and .9 or .4,'BORDER')
  if backdrop then
   if mini then backdrop:SetTexCoord(.25,.69,.24,.66)else backdrop:SetTexCoord(.05,.82,.12,.79)end
  end
  if not visible then
   text(view,on and'Pins hidden'or'Questing disabled',left+3,53,mapWidth-6,10,colors.ink,'CENTER')
   return
  end
  local entries={{'kill','Kill',.22,17},{'collect','Collect',.67,32},{'interact','Interact',.43,55},
   {'explore','Explore',.78,16},{'turnin','Turn in',.19,48}}
  if loader.MapOffers(prefs,which)then entries[#entries+1]={'start','Available',.8,55}end
  local size=loader.PinSize(14,loader.MapPinScale(prefs,which),get('iconScale',100))
  if loader.MapClustering(prefs,which)==1 then
   paint(view,left+mapWidth*.16-size/2,23+32-size/2,size,size,colors.ink,loader.art.kill,nil,nil,'OVERLAY')
   paint(view,left+mapWidth*.43-size/2,23+17-size/2,size,size,colors.ink,loader.art.kill,nil,nil,'OVERLAY')
  end
  for index,entry in ipairs(entries)do
   paint(view,left+mapWidth*entry[3]-size/2,23+entry[4]-size/2,size,size,colors.ink,loader.art[entry[1]],nil,nil,'OVERLAY')
   if legend then
    local column=(width-mapWidth-39)/2
    local x=31+mapWidth+((index-1)%2)*column
    local y=31+math.floor((index-1)/2)*21
    paint(view,x,y,14,14,colors.ink,loader.art[entry[1]],nil,nil,'OVERLAY')
    text(view,entry[2],x+18,y,column-19,10,colors.ink)
   end
  end
 end
 if section.id=='quest_pins'then
  local mapWidth=(width-42)/2
  draw('zone',16,mapWidth);draw('minimap',26+mapWidth,mapWidth)
 else draw(section.id=='quest_minimap'and'minimap'or'zone',16,math.min(155,width*.44),true)end
end
local raidPreviewChoices={
 {value=10,label='10-player raid'},
 {value=20,label='20-player raid'},
 {value=25,label='25-player raid'},
 {value=40,label='40-player raid'},
}
E.RaidPreviewChoices=raidPreviewChoices
local function raidPreviewSection(section)
 return section and(section.id=='group_raid_tiles'or section.id=='group_raid_text')
end
local function groupSample(view,section,get)
 local tiles=section.id=='group_raid_tiles'
 local raid=raidPreviewSection(section)
 local missing=view.sampleScene=='missing'
 if (raid or view.setupPreview)and E.GroupFramesLoader and E.GroupFramesLoader.RenderPreview and
  E.GroupFramesLoader.RenderPreview(view,tiles and'healingTiles'or view.sampleScene,view.savedSampleProfile,raid and'raid'or'party')then
  top(view,raid and (view.raidPreviewSize or 20)..'-player raid preview'or missing and'Missing group buff'or'Incoming party healing')
  return
 end
 top(view,raid and'Raid frames'or section.id=='group_party_text'and'Party frames'or missing and'Missing group buff'or'Incoming party healing')
 if E.GroupFrames and E.GroupFrames.RenderConfigEmbedded then
  E.GroupFrames.RenderConfigEmbedded(view,view.sampleScene,view.savedSampleProfile,raid and'raid'or'party')
  return
 end
 local width=math.min(145,math.floor((view:GetWidth()-40)/3))
 for i=1,3 do
  local x=14+(i-1)*(width+6)
  local hp=bar(view,x,42,width,25,.55+i*.1,i==3 and colors.green or colors.blue)
  if not missing and i==1 and get('showHeals',true)then accent(hp,width*.65,0,width*.2,25,colors.green,nil,.45)end
  text(view,({'Alyra','Brennan','Liora'})[i],x,46,width,10,colors.ink,'CENTER')
  if missing and i==2 then icon(view,'Spell_Holy_WordFortitude',x+2,70,16,colors.gold,.76)end
 end
end
local function combatMeter(view,_,get)
 local L=E.CombatMeterLoader
 if not(L and L.PaintPreview)then return end
 local cfg={}
 for key,fallback in pairs(E.CPA.defaults.combatMeter)do cfg[key]=get(key,fallback)end
 local sample=view.combatMeterSample or L.MakeView(view)
 view.combatMeterSample=sample
 local width,_,_,height,scale=L.Geometry(cfg)
 local fit=math.min(scale,math.max(1,view:GetWidth()-16)/width,math.max(1,view:GetHeight()-16)/height)
 sample:SetScale(fit)
 sample:ClearAllPoints();sample:SetPoint('TOP',view,'TOP',0,-8/fit)
 L.PaintPreview(sample,cfg,false,lookup('playerframe',view)('unitBarTexture',1))
end
-- Setup examples share the inspector's region pools. Never open the real
-- inventory, send a sighting, or make a secure action button for a sample.
local setupExamples={}
function setupExamples.general(view)
 chat(view,{},lookup('chat',view))
end
function setupExamples.itemrack(view)
 local get=lookup('itemrack',view)
 top(view,'Equipped trinkets')
 local start,size=centeredIcons(view,2,52,5)
 for i=1,2 do
  local texture=GetInventoryItemTexture and GetInventoryItemTexture('player',12+i)
  local quality=texture and GetInventoryItemQuality and GetInventoryItemQuality('player',12+i)
  local tint=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  local rim=tint and {tint.r,tint.g,tint.b}or colors.muted
  local x=start+(i-1)*(size+5)
  icon(view,texture or [[Interface\PaperDoll\UI-PaperDoll-Slot-Trinket]],x,31,size,rim)
 end
 foot(view,get('trinkets',true)and 'Hover a slot to choose a replacement.'or'Trinket buttons are hidden.')
end
function setupExamples.dungeonLoot(view)
 top(view,'The Deadmines  /  Edwin VanCleef')
 for i,entry in ipairs({{'INV_Sword_24','Cruel Barb','One-Hand'},{'INV_Chest_Leather_07',"Blackened Defias Armor",'Chest'}})do
  local y=26+(i-1)*41
  paint(view,12,y,view:GetWidth()-24,38,colors.back)
  icon(view,entry[1],15,y+2,34,colors.blue)
  text(view,entry[2],58,y+10,224,12,colors.blue)
  text(view,entry[3],view:GetWidth()-117,y+10,95,10,colors.muted,'RIGHT')
 end
end
function setupExamples.stormbar(view)
 local width=view:GetWidth()
 top(view,'StormBar')
 paint(view,8,34,width-16,30,colors.back)
 paint(view,8,63,width-16,1,colors.gold)
 icon(view,'INV_Misc_Bag_08',15,39,20,colors.gold)
 text(view,'12/66',40,41,52,11,colors.gold)
 text(view,'Gadgetzan',width/2-55,41,110,11,colors.gold,'CENTER')
 text(view,'19:15',width-78,41,40,11,colors.muted,'RIGHT')
 icon(view,'INV_Misc_Gear_01',width-34,39,20,colors.gold)
 text(view,'Right-click to customize. Drag in Arrange frames.',13,78,width-26,10,colors.muted)
end
function setupExamples.nearby(view)
 local rows=E.Nearby and E.Nearby.SampleRows
 local palette=E.ProgressBanners and E.ProgressBanners.NearbyColors
 if not rows then top(view,'Nearby targets unavailable');return end
 for i,entry in ipairs(rows)do
  local y=8+(i-1)*34
  local tint=palette and palette[entry.kind]or colors.gold
  paint(view,12,y,view:GetWidth()-24,31,colors.back)
  paint(view,12,y,2,31,tint)
  icon(view,entry.icon,18,y+2,27,tint)
  text(view,entry.name,54,y+7,184,12,tint)
  text(view,entry.label,view:GetWidth()-164,y+8,141,10,colors.muted,'RIGHT')
 end
end
function setupExamples.rings(view)
 if E.RadialRings and E.RadialRings.RenderSetupSample then return E.RadialRings.RenderSetupSample(view)end
 local cx,cy=math.floor(view:GetWidth()/2),math.floor(view:GetHeight()/2)
 for i,key in ipairs({'INV_Potion_54','INV_Misc_Food_15','INV_Drink_07','INV_Misc_Bandage_08','INV_Potion_76','INV_Misc_Rune_01'})do
  local angle=(i-1)*math.pi/3
  icon(view,key,cx-13+math.floor(43*math.cos(angle)),cy-13+math.floor(43*math.sin(angle)),26,i==1 and colors.gold or colors.muted)
 end
 icon(view,'INV_Jewelry_Ring_03',cx-14,cy-14,28,colors.gold)
end
function setupExamples.mouseover(view)
 local x=math.floor((view:GetWidth()-292)/2)
 top(view,'Mouseover casting')
 bar(view,x,40,185,27,.62,colors.green)
 text(view,'Alyra',x+8,46,120,11,colors.ink)
 text(view,'62%',x+126,46,51,11,colors.ink,'RIGHT')
 paint(view,x+82,48,27,27,{1,1,1},[[Interface\Cursor\Point]],false,1,'OVERLAY')
 icon(view,'Spell_Holy_FlashHeal',x+232,30,46,colors.gold)
 foot(view,'Cast on the hovered unit without changing targets.')
end
local renderers={general=general,bags=bags,resources=resources,nameplates=nameplates,playerframe=units,auras=auras,questing=questing,
 horizontalBars=units,auraTrackers=auras,groupFrames=groupSample,
 healing=healing,cooldowns=cooldowns,alerts=alerts,displays=displays,combatText=combatText,combatMeter=combatMeter,chat=chat,interface=interface,actionBars=interface,minimapControls=interface,tooltips=interface}
local defaults={general={title='Window and minimap'},bags={id='unified',title='Bag layout'},resources={id='layout',title='Layout'},
 horizontalBars={id='horizontal_timers',title='Cast bars'},auraTrackers={id='tracker_missing',title='Missing buff tracker'},
 nameplates={id='appearance',title='Appearance'},playerframe={title='Health and power bars'},auras={title='Buffs'},
 healing={title='Healing / Absorbs'},cooldowns={id='cooldown_numbers',title='Cooldown numbers'},alerts={title='Loss of Control'},
 displays={id='loot_progress',title='Loot & Progress'},combatText={id='combat_appearance',title='Shared appearance'},
 chat={title='Chat colors'},interface={id='experience',title='Experience display'},actionBars={id='action_layout',title='Action bar layout'},minimapControls={id='minimapLayout',title='Minimap'},tooltips={id='tooltipStyle',title='Tooltips'},questing={id='quest_pins',title='Map pins'},
 groupFrames={title='Party and Raid'},combatMeter={id='meter_display',title='Combat Meter'}}
function E.HasConfigSample(module,section)
 if section and section.id=='setupExample'then return setupExamples[module]~=nil end
 if not renderers[module]then return false end
 if not section then return true end
 local id=section.id or section.title
 if module=='horizontalBars'then return id=='horizontal_timers'or id=='cast_swing_appearance'end
 if module=='interface'then return id=='experience'or id=='characterSheet'end
 if module=='actionBars'then return id=='action_layout'or id=='action_bars'or id=='action_cast'end
 if module=='minimapControls'or module=='tooltips'then return true end
 if module=='bags'then return id=='unified'or id=='Sorting'or id=='Equipment quality borders'or id=='search'or id=='Hearthstone position'or section.positioning end
 if module=='chat'then return id=='colors'or id=='layout'end
 if module=='questing'then return id=='quest_pins'or id=='quest_map'or id=='quest_minimap'end
 return true
end
function E.CreateConfigSample(parent,width,height)
 local frame=CreateFrame('Frame',nil,parent);frame:SetSize(width,height)
 E.CPA.SetPanelAppearance(frame,'preview')
 frame.textures={};frame.labels={};frame.bars={}
 frame.labelsHost=CreateFrame('Frame',nil,frame);frame.labelsHost:SetAllPoints(frame)
 if frame.GetFrameLevel and frame.labelsHost.SetFrameLevel then frame.labelsHost:SetFrameLevel(frame:GetFrameLevel()+3)end
 return frame
end
function E.RenderConfigSample(view,module,section)
 view.textureCount=0;view.labelCount=0;view.barCount=0
 section=section or defaults[module]
 if view.unitFrameSample then view.unitFrameSample:Hide()end
 if view.ringSample then view.ringSample:Hide()end
 if view.nameplateSample then view.nameplateSample:Hide()end
 if view.groupFrameSample then view.groupFrameSample:Hide()end
 if view.tickerSample then view.tickerSample:Hide()end
 if view.auraSample then view.auraSample:Hide()end
 if view.setupAuras then for _,panel in ipairs(view.setupAuras)do panel:Hide()end end
 if view.timerSample then view.timerSample:Hide()end
 if view.resourceLayoutSample then view.resourceLayoutSample:Hide()end
 if view.combatMeterSample then view.combatMeterSample:Hide()end
 if view.actionCastSample and not(module=='actionBars'and section.id=='action_cast'and U.Get('interface','actionCast.enabled',false))then
  view.actionCastSample:Hide()
 end
 local render=renderers[module]
 local useLivePainter=not view.savedSampleProfile and not view.sampleScene
 local units=useLivePainter and E.PlayerFrame and E.PlayerFrame.PreviewUI
 local resourceHealing=module=='healing'and section.title=='Resources healing'
 local resourceSample=resourceHealing and'healing'or(module=='resources'and (section.id=='shield'or section.id=='text')and section.id or nil)
 if section.id=='setupExample'and setupExamples[module]then
  setupExamples[module](view)
 elseif section.id=='tracker_combatTimers'and E.PlayerAuras and E.PlayerAuras.CombatTimers then
  top(view,E.PlayerAuras.CombatTimers.Embedded(view))
 elseif module=='auras'and section.title=='Setup aura rows'then
  local get=lookup('auras',view)
  local custom=get('enabled',true)and(get('showCPABuffs',true)or get('showCPADebuffs',true))
  local live=custom and useLivePainter and E.PlayerAuras and E.PlayerAuras.RenderEmbedded
  if live then
   view.setupAuras=view.setupAuras or {}
   local width=math.floor(view:GetWidth()/2)
   for i,title in ipairs({'Buffs','Debuffs'})do
    local panel=view.setupAuras[i]
    if not panel then
     panel=CreateFrame('Frame',nil,view);panel.featureZoom=true;view.setupAuras[i]=panel
    end
    place(panel,view,(i-1)*width,21,width,view:GetHeight()-22)
    text(view,title,(i-1)*width,6,width,10,colors.gold,'CENTER')
    if live(panel,{title=title})then panel:Show()
    else text(view,'Hidden',(i-1)*width,58,width,10,colors.muted,'CENTER')end
   end
  else
  top(view,custom and'Storm UI buff and debuff rows'or'Blizzard buff and debuff rows')
  for i,key in ipairs(auraArt)do
   local size=custom and clamp(get('buffIconSize'),16,33,22)or 29
   icon(view,key,16+(i-1)*(size+(custom and 2 or 7)),30,size,custom and colors.blue or colors.muted)
   local debuffSize=custom and clamp(get('debuffIconSize'),16,33,23)or 29
   if i<=3 then icon(view,auraArt[#auraArt-i+1],16+(i-1)*(debuffSize+5),73,debuffSize,colors.red)end
  end
  end
 elseif (module=='playerframe'or section.id=='horizontal_timers'or section.id=='cast_swing_appearance')and units and units.RenderEmbedded then
  units.RenderEmbedded(view,section.id=='cast_swing_appearance'and defaults.horizontalBars or section)
 elseif useLivePainter and(module=='nameplates'or module=='questing'and section.id=='quest_badges')and E.Nameplates and E.Nameplates.RenderEmbedded then
  E.Nameplates.RenderEmbedded(view,section)
 elseif useLivePainter and(module=='resources'or resourceHealing)and E.RenderResourceConfigSample and E.RenderResourceConfigSample(view,resourceSample)then
 elseif module=='auras'and view.featureZoom and (section.title=='Debuff type colors'or section.title=='Debuff type priority')then
  debuffExample(view,section,lookup('auras',view))
 elseif useLivePainter and module=='auras'and E.PlayerAuras and E.PlayerAuras.RenderEmbedded and E.PlayerAuras.RenderEmbedded(view,section)then
 elseif render then render(view,section,lookup(module=='auraTrackers'and'auras'or render==interface and'interface'or module,view))end
 for i=view.textureCount+1,#view.textures do view.textures[i]:Hide()end
 for i=view.labelCount+1,#view.labels do view.labels[i]:Hide()end
 for i=view.barCount+1,#view.bars do view.bars[i]:Hide()end
end
local scenes={
 groupFrames={{value='healing',label='Incoming heal'},{value='missing',label='Missing group buff'}},
 resources={{value='default',label='Resources'},{value='healing',label='Incoming heal'},{value='cat',label='Cat Form'},{value='manaTick',label='Mana tick'}},
 nameplates={{value='default',label='Enemy nameplate'},{value='casting',label='Enemy casting'}},
}
local cooldownScenes={'active','combat','expiry'}
local inspectors=setmetatable({},{__mode='k'})
local function inspectorRender(inspector)
 local sample=inspector.sample
 if inspector.raidPreview then sample.raidPreviewSize=inspector.scene end
 sample.sampleScene=not inspector.raidPreview and inspector.scene~='default'and inspector.scene or nil
 sample.savedSampleProfile=inspector.original and inspector.snapshot or nil
 sample.sampleCompare=inspector.snapshot~=nil
 sample.sampleClock=inspector.elapsed
 E.RenderConfigSample(sample,inspector.module,inspector.section)
end
local function stopInspector(inspector)
 if not inspector.playing then return end
 inspector:SetScript('OnUpdate',nil);inspector.playing=nil;inspector.elapsed=nil
 inspector.play:SetText('Play')
end
local function reducedMotion()return E.ReducedMotion and E.ReducedMotion()end
local function updateInspectorMotion(inspector)
 local module,section=inspector.module,inspector.section
 local reduced=reducedMotion()
 if reduced then stopInspector(inspector)end
 local animate=module=='cooldowns'or not reduced and (module=='actionBars'and section and section.id=='action_cast'
  or module=='resources'and(inspector.scene=='cat'or inspector.scene=='manaTick'))
 if animate then
  inspector.play:ClearAllPoints();inspector.play:SetPoint('TOPLEFT',inspector,'TOPLEFT',inspector.scenes and 164 or 0,0)
  inspector.play:SetText(reduced and'Next state'or inspector.playing and'Stop'or'Play')
  inspector.play:Show()
 else inspector.play:Hide()end
 if inspector.scenes or animate or inspector.snapshot then inspector:Show()else inspector:Hide()end
end
function E.RefreshConfigPreviewMotion()
 for inspector in pairs(inspectors)do
  local wasPlaying=inspector.playing
  if inspector.section and (wasPlaying or inspector.sample:IsVisible())then
   updateInspectorMotion(inspector)
   if wasPlaying and not inspector.playing then inspectorRender(inspector)end
  end
 end
end
local function inspectorTick(inspector,elapsed)
 inspector.elapsed=inspector.elapsed+elapsed
 inspector.untilPaint=inspector.untilPaint-elapsed
 if inspector.elapsed>=6 then
  stopInspector(inspector);inspectorRender(inspector)
 elseif inspector.untilPaint<=0 then
  inspector.untilPaint=.075;inspectorRender(inspector)
 end
end
function E.AttachConfigPreviewControls(sample)
 local inspector=CreateFrame('Frame',nil,sample)
 inspector.sample=sample;inspector:SetSize(sample:GetWidth(),25)
 inspector:SetPoint('TOPLEFT',sample,'BOTTOMLEFT',0,-3)
 inspector.selector=U.Dropdown(inspector,'Scenario',156,function(self)
  E.ResourceChoiceMenu(self,inspector.scenes,inspector.scene,function(value)
   stopInspector(inspector);inspector.scene=value
   for _,choice in ipairs(inspector.scenes)do if choice.value==value then self:SetText(choice.label);break end end
   if E.DisplayConfigInspector then E.DisplayConfigInspector(inspector,inspector.module,inspector.section,inspector.snapshot)end
  end)
 end)
 inspector.selector:SetPoint('TOPLEFT',inspector,'TOPLEFT',0,0)
 inspector.compare=U.Button(inspector,'Show current',106,function()
  stopInspector(inspector);inspector.original=not inspector.original
  inspector.compare:SetText(inspector.original and'Show draft'or'Show current')
  inspectorRender(inspector)
 end)
 inspector.compare:SetPoint('TOPRIGHT',inspector,'TOPRIGHT',0,0)
 inspector.play=U.Button(inspector,'Play',90,function()
  if inspector.playing then stopInspector(inspector);inspectorRender(inspector);return end
  if inspector.module=='cooldowns'then
   local index=inspector.nextCooldownScene
   inspector.scene=cooldownScenes[index]
   inspector.nextCooldownScene=index%#cooldownScenes+1
  end
  if reducedMotion()then inspectorRender(inspector);return end
  inspector.playing=true;inspector.elapsed=0;inspector.untilPaint=0
  inspector.play:SetText('Stop');inspector:SetScript('OnUpdate',inspectorTick)
  inspectorRender(inspector)
 end)
 inspector:SetScript('OnHide',stopInspector)
 inspectors[inspector]=true
 inspector:Hide()
 return inspector
end
function E.DisplayConfigInspector(inspector,module,section,snapshot)
 local id=section and (section.id or section.title)
 if inspector.module~=module or inspector.sectionID~=id or inspector.snapshot~=snapshot then
  stopInspector(inspector)
  inspector.module,inspector.sectionID,inspector.snapshot=module,id,snapshot
  inspector.raidPreview=module=='groupFrames'and raidPreviewSection(section)
  inspector.scenes=inspector.raidPreview and raidPreviewChoices or scenes[module]
  inspector.scene=inspector.raidPreview and(inspector.sample.raidPreviewSize or 20)or inspector.scenes and inspector.scenes[1].value
  inspector.nextCooldownScene=1
  inspector.original=nil;inspector.compare:SetText('Show current')
 end
 inspector.section=section
 local choices=inspector.scenes
 if choices then
  for _,choice in ipairs(choices)do if choice.value==inspector.scene then inspector.selector:SetText(choice.label);break end end
  inspector.selector:Show()
 else inspector.selector:Hide()end
 if snapshot then inspector.compare:Show()else inspector.compare:Hide()end
 inspector:SetWidth(inspector.sample:GetWidth())
 updateInspectorMotion(inspector)
 inspectorRender(inspector)
end
local beforeProfileChange=E.BeforeProfileChange
E.BeforeProfileChange=function(...)
 for inspector in pairs(inspectors)do stopInspector(inspector)end
 if beforeProfileChange then beforeProfileChange(...)end
end
function E.RefreshGeneralSample(page,group)
 local sample=page.generalSamples and page.generalSamples[group]
 if sample then E.RenderConfigSample(sample,'general',{title=group})end
end
end

-- Section selection for schema pages. The existing rows still own every edit,
-- including visibility rules, protected actions, reset handlers and search.
do
local E=EpochModsStormscion
local U=E.ResourceConfigUI
local controls=E.UIControls
local white=[[Interface\Buttons\WHITE8X8]]
local icons=[[Interface\Icons\]]
local defaultIconCoords={.08,.92,.08,.92}
local WIDTH,ROW,DETAIL=216,26,230
local BADGE_WIDTH,BADGE_INSET=42,4
local shortTitles={['Equipment quality borders']='Quality borders',['Low resource and potion cooldown']='Low resource alert',
 ['Blizzard cast bar']='Blizzard cast bar styling'}
local prefixColors={['Global:']='|cffacd1ff',['Buff:']='|cff9cdda9',['Debuff:']='|cfff2a79c',
 ['Party:']='|cff9cdda9',['Raid:']='|cffe1bcfa',['Map:']='|cffacd1ff'}
local prefixOrder={'Global:','Buff:','Debuff:','Party:','Raid:','Map:',''}
local groupedTitles={
 auras={['Both aura rows']='Global: Aura appearance',Buffs='Buff: Layout',Debuffs='Debuff: Layout',
  ['Debuff backdrop']='Debuff: Backdrop',['Debuff type colors']='Debuff: Type colors',
  ['Debuff type priority']='Debuff: Type priority',['Blizzard aura frames']='Global: Blizzard auras'},
 auraTrackers={tracker_effects='Global: Effects and alerts',tracker_missing='Buff: Missing',
  tracker_procs='Buff: Proc Tracker',tracker_priorityDebuffs='Debuff: Priority'},
 nameplates={appearance='Global: Appearance',auraIcons='Global: Aura display',buffs='Buff: Icons',debuffs='Debuff: Icons'},
 groupFrames={group_layout='Global: Layout',group_tracking='Global: Tracking',group_badges='Global: Indicators',
  group_bindings='Global: Bindings',group_party_text='Party: Text',group_raid_text='Raid: Text',
  group_raid_tiles='Raid: Healing Tiles'},
 questing={quest_pins='Map: Pins',quest_map='Map: World',quest_minimap='Map: Minimap',quest_tracking='Map: Tracking'},
}
function E.ConfigSectionLabel(module,section)
 local grouped=groupedTitles[module]
 return grouped and grouped[section.id or section.title]or shortTitles[section.title]or section.title
end
local function groupSections(module,blocks)
 if not groupedTitles[module]and module~='cooldowns'then return blocks end
 local groups={}
 for _,block in ipairs(blocks)do
  local prefix=E.ConfigSectionLabel(module,block):match('^(%a+:) ')
  local key=prefixColors[prefix]and prefix or ''
  local group=groups[key]or {};groups[key]=group
  group[#group+1]=block
 end
 local ordered={}
 for _,key in ipairs(prefixOrder)do
  local group=groups[key]
  if group then for _,block in ipairs(group)do ordered[#ordered+1]=block end end
 end
 return ordered
end
local sectionSwitches={
 bags={unified='unified.enabled',search='search.enabled',['Equipment quality borders']='equipmentQualityBorders'},
 nameplates={debuffs='npDebuffs',buffs='npBuffs',auraIcons='npDots'},
 playerframe={['Blizzard cast bar']='castBarAdjust',['Five-second rule']='priestFiveSecond'},
 auras={Buffs='showCPABuffs',Debuffs='showCPADebuffs',['Debuff backdrop']='priestDebuffBackground'},
 auraTrackers={
  tracker_missing='trackers.missing.enabled',tracker_procs='trackers.procs.enabled',
  tracker_priorityDebuffs='trackers.priorityDebuffs.enabled',tracker_triggers='trackers.triggers.enabled',
  tracker_colors='enabled'},
 healing={['Unit frame healing']='nativeHealPrediction.enabled',['Resources healing']='healPrediction'},
 alerts={['Loss of Control']='loc.enabled',['Outgoing interrupts']='outgoing.enabled',['Low resource and potion cooldown']='low.enabled'},
 cooldowns={cooldown_numbers='text',cooldown_swipes='swipe'},
 displays={loot_progress='loot.enabled',scrolling_text='combat.enabled',text_ready='combat.ready'},
 actionBars={action_layout='actionLayout.enabled',action_cast='actionCast.enabled'},
 tooltips={tooltipStyle='tooltipStyle.enabled'},minimapControls={minimapLayout='minimapLayout.enabled'},
}
function E.CreateFocusChoice(parent,width,height,withIcon)
 local b=CreateFrame('Button',nil,parent);b:SetSize(width,height)
 b.selected=b:CreateTexture(nil,'BACKGROUND');b.selected:SetTexture(white);b.selected:SetAllPoints(b);b.selected:Hide()
 controls.ThemeColor(b.selected,'SetVertexColor',{.18,.28,.35,.77},{.12,.22,.31,1})
 b.edge=b:CreateTexture(nil,'ARTWORK')
 b.edge:SetTexture(white);b.edge:SetVertexColor(.64,.8,.94,1)
 b.edge:SetPoint('TOPLEFT',b,'TOPLEFT',0,-2);b.edge:SetPoint('BOTTOMLEFT',b,'BOTTOMLEFT',0,2);b.edge:SetWidth(2);b.edge:Hide()
 if withIcon then
  b.art=b:CreateTexture(nil,'ARTWORK');b.art:SetSize(14,14);b.art:SetTexCoord(.08,.92,.08,.92)
 end
 b.labelX=withIcon and 26 or 8
 b.title=U.Text(b,'',b.labelX,-2,10,width-b.labelX-5)
 b.title:SetHeight(height>27 and 19 or height);b.title:SetJustifyV('MIDDLE')
 if height<=27 then b.title:SetPoint('TOPLEFT',b,'TOPLEFT',b.labelX,0)end
 if b.art then b.art:SetPoint('RIGHT',b.title,'LEFT',-5,0)end
 if height>27 then b.summary=U.Text(b,'',b.labelX,-16,9,width-b.labelX-7);b.summary:SetHeight(13);controls.TextTone(b.summary,'muted',{.68,.71,.73})end
 if b.SetHighlightTexture and b.GetHighlightTexture then
  b:SetHighlightTexture(white);b:GetHighlightTexture():SetVertexColor(.7,.82,.96,.12)
 end
 return b
end
function E.SetFocusChoice(button,title,icon,detail,active,coords)
 button.title:SetText(title)
 if button.art then
  button.art:SetTexture(icon and (icon:find('^Interface\\')and icon or icons..icon)or nil)
  button.art:SetTexCoord(unpack(coords or defaultIconCoords))
 end
 if button.summary then button.summary:SetText(detail or'')end
 if active then button.selected:Show();button.edge:Show();controls.TextTone(button.title,'accent',{.95,.83,.56})
 else button.selected:Hide();button.edge:Hide();controls.TextTone(button.title,'ink',{.89,.9,.92})end
end
local function fieldValue(module,field)
 if not field.key then return end
 return U.FieldValue(field.module or module,field)
end
local function sectionSwitch(module,block)
 local keys=sectionSwitches[module]
 local key=keys and keys[block.id or block.title]
 local fields=block.fields or{}
 if not key and #fields==1 and fields[1].type=='toggle'then key=fields[1].key end
 if not key then return end
 for _,field in ipairs(fields)do
  if field.key==key and field.type=='toggle'and E.ConfigFieldVisible(field.module or module,field)then return field end
 end
end
local function summary(module,block)
 if module=='bags'then
  if block.id=='unified'then
   if not U.Get('bags','unified.enabled',false)then return 'Separate windows'end
   local columns=U.Get('bags','unified.columns',3)
   local scale=U.Get('bags','unified.scale',100)
   return (columns==3 and'Auto columns'or columns..' columns')..' / '..scale..'%'
  elseif block.id=='Sorting'then
   return U.Get('bags','qualityFirst',true)and'Higher quality first'or'Standard item order'
  elseif block.id=='Equipment quality borders'then
   if U.Get('bags','equipmentQualityBorders',true)and U.Get('bags','excludeBagBarQualityBorders',true)then return 'Bag buttons excluded'end
  end
 end
 for _,field in ipairs(block.fields or{})do
  if field.type=='select'and E.ConfigFieldVisible(field.module or module,field)then
   local label=(field.options or{})[fieldValue(module,field)]
   if type(label)=='string'then return label end
  end
 end
end
local function cooldownOverrides(block)
 local details
 for _,field in ipairs(block.fields or{})do
  if field.key and field.key:find('^surfaces%.')then
   local value=fieldValue('cooldowns',field)
   local current
   if field.type=='select' and value~=field.default then
    current=field.options[value]
   elseif field.type=='range' and E.ConfigFieldVisible('cooldowns',field)then
    current=E.ConfigValueText(value,nil,'%')
   end
   if current then
    local label=field.type=='range'and 'Swipe strength'or field.label
    local shared=E.ConfigOverrideValueText('cooldowns',field)
    local detail=label..'\n  Current  '..current
    if shared then detail=detail..'\n  Shared  '..shared end
    details=details and (details..'\n\n'..detail)or detail
   end
  end
 end
 return details
end
local function dismiss()
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if E.HideSpellSearch then E.HideSpellSearch()end
end
local function refresh(page)
 dismiss();page.refresh()
end
local function build(page)
 local f=CreateFrame('Frame',nil,page);f:SetWidth(704);f.rows={}
 page.focusRail=f
 if not page.hideFocusPreview and E.HasConfigSample and E.HasConfigSample(page.module)then
  f.sample=E.CreateConfigSample(f,704-DETAIL,117)
  f.sample.featureZoom=true
  f.sample:SetPoint('TOPLEFT',f,'TOPLEFT',DETAIL,0)
  if E.AttachConfigPreviewControls then f.preview=E.AttachConfigPreviewControls(f.sample)end
 end
 return f
end
function E.CreateFocusToggle(rail,row)
 local badge=CreateFrame('Button',nil,rail)
 badge:SetSize(BADGE_WIDTH,20);badge:SetPoint('RIGHT',row,'RIGHT',-BADGE_INSET,0)
 badge:SetFrameLevel(row:GetFrameLevel()+1)
 badge:EnableMouse(true)
 if badge.RegisterForClicks then badge:RegisterForClicks('LeftButtonUp')end
 controls.StyleField(badge)
 badge.label=U.Text(badge,'',0,0,10,BADGE_WIDTH);badge.label:SetAllPoints(badge);badge.label:SetJustifyH('CENTER')
 badge.label:SetJustifyV('MIDDLE');U.Font(badge.label,10,'OUTLINE')
 if badge.SetHighlightTexture and badge.GetHighlightTexture then
  badge:SetHighlightTexture(white);badge:GetHighlightTexture():SetVertexColor(.7,.82,.96,.16)
 end
 return badge
end
function E.SetFocusToggle(badge,on)
  controls.ThemeColor(badge,'SetBackdropColor',on and {.13,.25,.16,1}or{.15,.13,.13,1},
   on and {.04,.17,.08,1}or{.09,.06,.06,1})
  controls.ThemeColor(badge,'SetBackdropBorderColor',on and {.39,.67,.45,1}or{.51,.49,.48,1},
   on and {.68,.94,.71,1}or{.81,.76,.74,1})
  badge.label:SetText(on and'On'or'Off')
  controls.TextTone(badge.label,'ink',on and {.72,.97,.74,1}or{.92,.84,.82,1})
end
local function buildRow(page,rail,index)
 local row=E.CreateFocusChoice(rail,WIDTH,ROW-1,page.module=='automation')
 if row.title.SetWordWrap then row.title:SetWordWrap(false)end
 U.Divider(row,'BOTTOM',0,5,.33)
 row:SetScript('OnClick',function(self)
  if self.block~=rail.selected then rail.selected=self.block;refresh(page)end
 end)
 local badge=E.CreateFocusToggle(rail,row)
 badge:SetScript('OnClick',function(self)
  local field=self.field
  if not field then return end
  E.HideConfigTooltip(self)
  U.SetToggle(page.module,field,not fieldValue(page.module,field))
 end)
 U.Tip(badge,function(self)
  if not self.field then return end
  return fieldValue(page.module,self.field)and 'Click to turn off.'or 'Click to turn on.'
 end)
 if page.module=='cooldowns'then
  local dot=row:CreateTexture(nil,'ARTWORK')
  dot:SetTexture([[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]])
  dot:SetSize(5,5);dot:SetVertexColor(.91,.76,.44,1)
  row.overrideDot=dot
 end
 row.badge=badge;rail.rows[index]=row;return row
end
local function hideRow(row)
 row.badge:Hide();row:Hide()
end
local function layoutRow(page,rail,index,block,offset,x)
 local row=rail.rows[index]or buildRow(page,rail,index)
 if row.offset~=offset or row.columnX~=x then row:ClearAllPoints();row:SetPoint('TOPLEFT',rail,'TOPLEFT',x,-offset);row.offset=offset;row.columnX=x end
 local field=sectionSwitch(page.module,block);row.block=block
 row.badge.field=field
 if row.SetHitRectInsets then row:SetHitRectInsets(0,field and BADGE_WIDTH+BADGE_INSET or 0,0,0)end
 local label=E.ConfigSectionLabel(page.module,block)
 local title=label
 local prefix,name=title:match('^(%a+:) (.+)$')
 local color=prefixColors[prefix]
 if color then title=color..prefix..'|r '..name end
 local overrides
 if page.module=='cooldowns'then
  overrides=cooldownOverrides(block)
  local dot=row.overrideDot
  if overrides then
   dot:SetPoint('RIGHT',row,'RIGHT',field and -52 or -9,0);dot:Show()
  else dot:Hide()end
 end
 E.SetFocusChoice(row,title,block.icon,nil,rail.selected==block,block.iconCoords)
 local rightPadding=field and 54 or 7
 if overrides then rightPadding=rightPadding+12 end
 row.title:SetWidth(WIDTH-row.labelX-rightPadding)
 if row.art then row.art:ClearAllPoints();row.art:SetPoint('RIGHT',row.title,'LEFT',-5,0)end
 local detail=overrides or summary(page.module,block)
 U.Tip(row,'Open '..label..' settings'..(detail and((overrides and '\n\n'or '\n')..detail)or''))
 if field then
  local on=fieldValue(page.module,field)
  E.SetFocusToggle(row.badge,on)
  row.badge:Show()
 else row.badge:Hide()end
 row:Show()
end
local function layoutSample(page,rail,x,y,width)
 local sample=rail.sample
 sample:ClearAllPoints();sample:SetPoint('TOPLEFT',rail,'TOPLEFT',x,y)
 if page.module=='groupFrames'then
  local id=rail.selected.id
  sample:SetHeight((id=='group_raid_tiles'or id=='group_raid_text')and 248 or 117)
 end
 sample:SetWidth(width);sample:Show()
 if rail.preview then E.DisplayConfigInspector(rail.preview,page.module,rail.selected)
 else E.RenderConfigSample(sample,page.module,rail.selected)end
 return sample:GetHeight()+(rail.preview and rail.preview:IsShown()and rail.preview:GetHeight()+3 or 0)
end
local function placeRail(rail,page,y,height)
 rail:SetHeight(height);rail:ClearAllPoints();rail:SetPoint('TOPLEFT',page,'TOPLEFT',8,y);rail:Show()
end
function E.LayoutConfigFocus(page,y,active)
 local module=page.module
 local visual=not page.hideFocusPreview and E.HasConfigSample and E.HasConfigSample(module)
 if not visual and not page.focusSections then return y end
 local f=page.focusRail
 if not active and not visual then
  if f then
   if f.preview then f.preview:Hide()end
   f:Hide()
  end
  return y
 end
 local blocks={}
 local firstVisual
 for _,block in ipairs(page.blocks)do
  if not block.searchOnly and not block.retired and(not block.visible or block.visible())then
   blocks[#blocks+1]=block
  end
 end
 blocks=groupSections(module,blocks)
 if visual then for _,block in ipairs(blocks)do if E.HasConfigSample(module,block)then firstVisual=block;break end end end
 if (not firstVisual and not page.focusSections)or #blocks==0 then
  if f then f:Hide()end;return y
 end
 if #blocks==1 and page.focusSections~='always'then
  if not firstVisual or active and firstVisual.inlineLayout then
   if f then f:Hide()end;return y
  end
  f=f or build(page)
  f.first,f.selected=firstVisual,firstVisual
  for _,row in ipairs(f.rows)do hideRow(row)end
  local height=layoutSample(page,f,0,0,704)
  placeRail(f,page,y,height)
  return y-height-8,firstVisual
 end
 f=f or build(page)
 f.first=blocks[1]
 local selectedAvailable
 for _,block in ipairs(blocks)do if f.selected==block then selectedAvailable=true;break end end
 if not selectedAvailable then f.selected=blocks[1] end
 local stacked=E.ConfigStacked and E.ConfigStacked()
 local columns=stacked and 3 or 1
 local rowStep=E.ConfigCompact and E.ConfigCompact() and ROW-1 or ROW
 local railHeight=math.ceil(#blocks/columns)*rowStep
 for i,block in ipairs(blocks)do
  layoutRow(page,f,i,block,math.floor((i-1)/columns)*rowStep,((i-1)%columns)*(WIDTH+10))
 end
 for i=#blocks+1,#f.rows do hideRow(f.rows[i])end
 -- The Resources editor provides the interactive sample while enabled.
 local sample=f.sample and (not active or not f.selected.inlineLayout)and E.HasConfigSample(module,f.selected)
 local sampleHeight=0
 if sample then
  sampleHeight=layoutSample(page,f,stacked and 0 or DETAIL,stacked and -railHeight-8 or 0,stacked and 704 or 704-DETAIL)
 elseif f.sample then
  if f.preview then f.preview:Hide()end
  f.sample:Hide()
 end
 local height=stacked and(railHeight+(sample and sampleHeight+8 or 0))or math.max(sampleHeight,railHeight)
 placeRail(f,page,y,height)
 if stacked or f.selected.inlineLayout then return y-height-8,f.selected end
 return y-sampleHeight-(sample and 8 or 0),f.selected,8+DETAIL,y-height
end
function E.RefreshTooltipConfigSample(page)
 local rail=page and page.module=='tooltips'and page:IsShown()and page.focusRail
 local section=rail and rail:IsShown()and rail.sample and rail.sample:IsShown()and rail.selected
 if section and section.id and section.id:find('^tooltip')then
  if rail.preview then E.DisplayConfigInspector(rail.preview,page.module,section)
  else E.RenderConfigSample(rail.sample,page.module,section)end
 end
end
function E.SelectConfigSection(module,id)
 if not E.configWindow or not E.SelectConfigPage(module)then return false end
 local window=E.configWindow
 local page=window.pages[window.selectedTab]
 if page.module~=module then return false end
 for _,block in ipairs(page.blocks or{})do
  if (block.id or block.title)==id and not block.retired and not block.searchOnly and (not block.visible or block.visible())then
   if page.focusRail and page.focusRail:IsShown()then page.focusRail.selected=block
   else block.collapsed=false end
   refresh(page)
   if window.ScrollTo then
    local _,_,_,_,y=block.header:GetPoint()
    local rail=page.focusRail
    window.ScrollTo(rail and rail:IsShown()and 0 or math.max(0,-(y or 0)-12))
   end
   return true
  end
 end
 return false
end

-- Account controls keep their original handlers and anchors. The General
-- switcher arranges the selected group beneath one compact row.
local function remember(page,group)
 local top=-math.huge
 for _,control in ipairs(group.controls)do
  if not group.focusAnchors[control]then
   local point,parent,relative,x,y=control:GetPoint()
   group.focusAnchors[control]={point=point,parent=parent,relative=relative,x=x,y=y,shown=control:IsShown()~=false}
  end
  local a=group.focusAnchors[control]
  if (a.parent==page or a.parent==nil)and type(a.y)=='number'then top=math.max(top,a.y)end
 end
 return top
end
local function putGeneral(page,group,delta,shown)
 for _,control in ipairs(group.controls)do
  local a=group.focusAnchors[control]
  if a.point and (a.parent==page or a.parent==nil)and a.y then
   control:ClearAllPoints();control:SetPoint(a.point,a.parent,a.relative,a.x,a.y+delta)
  end
  if shown and a.shown then control:Show()else control:Hide()end
 end
end
function E.LayoutGeneralFocus(page,searching)
 if not page.searchGroups then return end
 local rail=page.generalFocus
 if searching then
  if rail and not rail.searching then
   rail.searching=true;rail:Hide()
   for _,group in ipairs(page.searchGroups)do
    if group.focusAnchors then remember(page,group);putGeneral(page,group,0,true)end
   end
  end
  return
 end
 if not rail then
  rail=CreateFrame('Frame',nil,page);rail:SetSize(704,31);rail:SetPoint('TOPLEFT',page,'TOPLEFT',8,-5)
  U.Divider(rail,'BOTTOM',0,0,.66)
  rail.buttons={};rail.selected=1;page.generalFocus=rail
 end
 rail.searching=false;rail:Show()
 local count=#page.searchGroups
 local topInset=E.ConfigCompact and E.ConfigCompact() and 42 or 49
 local width=math.floor((704-(count-1)*5)/count)
 for i,group in ipairs(page.searchGroups)do
  local button=rail.buttons[i]
  if not button then
   button=E.CreateFocusChoice(rail,width,26);rail.buttons[i]=button
   button:SetScript('OnClick',function()
    rail.selected=i;dismiss();E.LayoutGeneralFocus(page,false)
   end)
  end
  button:SetWidth(width);button:ClearAllPoints();button:SetPoint('TOPLEFT',rail,'TOPLEFT',(i-1)*(width+5),0)
  button.title:SetWidth(width-button.labelX-5)
  E.SetFocusChoice(button,group.title,nil,nil,i==rail.selected)
  group.focusAnchors=group.focusAnchors or{}
  local top=remember(page,group)
  putGeneral(page,group,top==-math.huge and 0 or -topInset-top,i==rail.selected)
 end
end
end

-- Native layout preview with one inspector shared by configuration and arrangement.
do
(function()
local E=EpochModsStormscion
local U=E and E.ResourceConfigUI
if not U then return end
local R=function()return E.Resources end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local LINE=[[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\TimerLine.tga]]
local METER_LINE=[[Interface\AddOns\EpochModsStormscion\Media\ResourceHUD\MeterLine.tga]]
local ROW_WIDTH,ROW_HEIGHT=332,20
local ROW_TOP,EDITOR_PREVIEW_BOTTOM=146,182
local ACTION_WIDTH=22
local ACTION_COLUMNS={208,232,257,283,308}
local PREVIEW_TOP,PREVIEW_READOUT_SPACE=22,30
local ADD_CONTROLS_Y=(PREVIEW_TOP+EDITOR_PREVIEW_BOTTOM-PREVIEW_READOUT_SPACE)/2
local PREVIEW_X,PREVIEW_ICON=172,15
local PREVIEW_ICON_GAP,PREVIEW_LABEL_WIDTH=4,40
local HOVER_GRACE,TOOLS_WIDTH,TOOLS_SPACE=1.1,98,26
local editor,details
local samples=setmetatable({},{__mode='k'})
function E.ApplyResourceConfigScale()
 local scale=E.GetConfigScale()
 if details then details:SetScale(details.dock and 1 or scale)end
end
local function visible(w)return w and(w.IsVisible and w:IsVisible()or(not w.IsVisible and w:IsShown()))end
local function status(ok,message)
 if ok==false and message then E.Print(message)end
 if ok~=false then E.RefreshConfigFooterAfterEdit()end
end
local function sideName(model,side)if model.horizontal then return side=='left'and'Top'or'Bottom'end;return side=='left'and'Left'or'Right'end
local function fieldVisible(f)
 if f.visible and not f.visible()then return false end
 local rule=f.visibleWhen;if not rule then return true end
 local value=U.Get('resources',rule.key)
 if rule.notEquals~=nil then return value~=rule.notEquals end
 return value==rule.equals
end
local function clone(t)local r={};for k,v in pairs(t)do r[k]=v end;return r end
local function smallButton(parent,label,width,fn)
 local b=U.Button(parent,label,width,fn);b:SetHeight(ROW_HEIGHT);U.Font(b:GetFontString(),9);return b
end
local function saveDetails(w)
 local point,_,relative,x,y=w:GetPoint()
 EpochModsStormscionDB.resourceDetailsWindow={point=point,relative=relative,x=x,y=y}
end
local function foregroundDetails(w)
 if w.dock then return end
 -- Both windows use DIALOG. A UIParent sibling otherwise starts below the
 -- main window's nested scroll/content frames, exposing their text through
 -- our backdrop. Raise the entire details tree before creating its controls.
 local main=E.configWindow;local level=main and main:GetFrameLevel()or 0
 if main and main.content then level=math.max(level,main.content:GetFrameLevel())end
 w:SetFrameStrata('DIALOG');w:SetFrameLevel(math.max(w:GetFrameLevel(),level+40))
end
local function finishDetails(w,apply)
 local saved=w.resourceSnapshot
 w.resourceSnapshot=nil
 if w.blocker then w.blocker:Hide()end
 if saved and not apply then
  local settings=E.Settings('resources')
  wipe(settings)
  for key,value in pairs(saved)do settings[key]=value end
  E.CPA.RequestApply('resources')
  E.RefreshConfigFooterAfterEdit()
 end
end
local function buildDetails()
 if details then return details end
 local w=CreateFrame('Frame','EpochModsResourceDetails',UIParent);details=w;w.pages={}
 w:SetSize(400,470);w.uiPopupBounds=true;w:SetFrameStrata('DIALOG')
 foregroundDetails(w)
 w.title=U.Text(w,'Resource settings',12,-10,12,254);w.title:SetHeight(18)
 w.subtitle=U.Text(w,'Changes apply live outside combat.',12,-31,9,370);w.subtitle:SetHeight(16)
 U.Divider(w,'TOP',-49,12,.72)
 local function dismiss()
  w:Hide()
  if w.dock and w.dock.page.refresh then w.dock.page.refresh()end
 end
 w:SetScript('OnHide',function()
  if E.HideSpellSearch then E.HideSpellSearch()end
  if w.resourceSnapshot and ColorPickerFrame and ColorPickerFrame:IsShown()then ColorPickerFrame:Hide()end
  finishDetails(w,false)
  if E.RefreshResourceEditor then E.RefreshResourceEditor()end
 end)
 E.CPA.ConfigureArrangementPanel(w,{dismiss=dismiss,onMoved=saveDetails,canDrag=function(self)
  if self.dock or InCombatLockdown()then return false end
  foregroundDetails(self);return true
 end})
 w.apply=smallButton(w,'Apply',80,function()finishDetails(w,true);w:Hide()end)
 w.apply:SetPoint('BOTTOMRIGHT',w,'BOTTOMRIGHT',-12,14);w.apply:Hide()
 w:SetScale(E.GetConfigScale())
 w.scroll=CreateFrame('ScrollFrame',nil,w);w.scroll:SetSize(352,350);w.scroll:SetPoint('TOPLEFT',w,'TOPLEFT',12,-54)
 w.content=CreateFrame('Frame',nil,w.scroll);w.content:SetSize(352,350);w.scroll:SetScrollChild(w.content)
 w.bar=CreateFrame('Slider',nil,w);E.UIControls.Scrollbar(w.bar,12,350)
 w.bar:SetPoint('TOPLEFT',w.scroll,'TOPRIGHT',8,0);w.bar:SetValueStep(24)
 local syncing=false
 local function scrollTo(v)
  v=math.max(0,math.min(w.range or 0,tonumber(v)or 0));w.offset=v;w.scroll:SetVerticalScroll(v);w.scroll:SetHorizontalScroll(0)
  if not syncing then syncing=true;w.bar:SetValue(v);syncing=false end
 end
 w.bar:SetScript('OnValueChanged',function(_,v)scrollTo(v)end)
 w.scroll:EnableMouseWheel(true);w.scroll:SetScript('OnMouseWheel',function(_,delta)scrollTo((w.offset or 0)-delta*36)end)
 w.SetScroll=scrollTo
 w.move=smallButton(w,'Swap bar with...',nil,function()
  local key=w.lane;if not key then return end
  local model=R().TimerLanes.GetLayout();local options={}
  for _,side in ipairs({'left','right'})do for _,item in ipairs(model[side].items)do
   if item.kind=='lane'and item.key~=key then options[#options+1]={value=item.key,label=sideName(model,side)..': '..item.role..' - '..item.label}end
  end end
  E.ResourceChoiceMenu(w.move,options,nil,function(target)
   status(R().TimerLanes.SwapAssignments(key,target));E.OpenResourceDetails('lane',target,w.resourceSnapshot~=nil)
  end)
 end);w.move:SetPoint('BOTTOMLEFT',w,'BOTTOMLEFT',12,14)
 w:Hide();return w
end
local function positionDetails(w,dock)
 if w.dock==dock and w.placed then return end
 w.dock,w.placed=dock,true
 w:ClearAllPoints()
 if dock then
  if w.SetParent then w:SetParent(dock)end
  w:SetFrameStrata(dock.GetFrameStrata and dock:GetFrameStrata()or'DIALOG');w:SetFrameLevel(dock:GetFrameLevel()+2)
  w:SetScale(1);w:SetWidth(dock:GetWidth());w:SetClampedToScreen(false)
  w.scroll:SetWidth(dock:GetWidth()-32);w.content:SetWidth(w.scroll:GetWidth())
  w:SetPoint('TOPLEFT',dock,'TOPLEFT',0,-(dock.baseHeight or dock:GetHeight())-8)
 else
  if w.SetParent then w:SetParent(UIParent)end
  w:SetSize(400,470);w:SetClampedToScreen(true);w:SetScale(E.GetConfigScale())
  w.scroll:SetSize(352,350);w.content:SetWidth(352)
  local saved=EpochModsStormscionDB.resourceDetailsWindow or{}
  local valid={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
  if valid[saved.point]and valid[saved.relative]then
   w:SetPoint(saved.point,UIParent,saved.relative,tonumber(saved.x)or 0,tonumber(saved.y)or 0)
  else w:SetPoint('TOPLEFT',E.configWindow or UIParent,'TOPRIGHT',12,0)end
  foregroundDetails(w)
 end
end
local function detailFields(kind,key)
 local lane=kind=='lane'or kind=='readout'
 local lanes=R().TimerLanes;if lane and lanes.EnsureEditorSection then lanes.EnsureEditorSection(key)end
 local schema=E.CPA.schemas.resources;local fields={};local id=lane and'lane_'..key or key
 local sharedText={readoutFormat=true,['common.abbreviated']=true,['common.fontSize']=true,['common.outline']=true,
  statusTextInherit=true,statusTextAuraTint=true,['common.warnings']=true,statusIcons=true,statusIconSquares=true}
 local segmentText={textEnabled=true,textMode=true,textColor=true,hideText=true,stackedReadout=true,textFontSize=true,textOutline=true}
 for _,section in ipairs(schema.sections)do
  for _,f in ipairs(section.fields)do
   if kind~='status' and section.id==id or kind=='status' and
    (sharedText[f.key] or section.id==key and f.key and segmentText[f.key:match('%.([^.]*)$')])then
    fields[#fields+1]=clone(f)
   end
  end
 end
 if kind=='lane'and not schema.compactControls then
  local sourceKey='lanes.'..key..'Source'
  fields[#fields+1]={key='lanes.castWidth',label='Cast width',type='range',min=3,max=20,step=.5,visibleWhen={key=sourceKey,equals=2}}
  fields[#fields+1]={key='lanes.swingWidth',label='Swing width',type='range',min=1,max=20,step=.5,visible=function()local s=R().GetSettings().lanes[key..'Source'];return s==9 or s==10 end}
  fields[#fields+1]={key='lanes.width',label='Duration bar width',type='range',min=1,max=20,step=.5,visible=function()local s=R().GetSettings().lanes[key..'Source'];return s~=2 and s~=9 and s~=10 end}
  fields[#fields+1]={key='lanes.opacity',label='Fill opacity (all bars)',type='range',min=0,max=100,step=5}
  fields[#fields+1]={key='lanes.backdropColor',label='Backdrop color (all bars)',type='color'}
  fields[#fields+1]={key='lanes.backdropOpacity',label='Backdrop opacity (all bars)',type='range',min=0,max=100,step=5}
 end
 if kind=='lane'and schema.compactControls then
  for _,section in ipairs(schema.sections)do if section.id=='combo'then for _,original in ipairs(section.fields)do
   local field=clone(original);local rule=field.visibleWhen;local applicable=field.visible
   field.visible=function()
    local l=R().TimerLanes
    return l.HasListCombo and l.HasListCombo(l.GetItems(key))and(not applicable or applicable())
     and(not rule or U.Get('resources',rule.key)==rule.equals)
   end
   fields[#fields+1]=field
  end end end
 end
 for _,f in ipairs(fields)do if f.type=='select'then f.menu=true end end
 return fields
end
function E.RefreshResourceDetails()
 local w=details;if not visible(w)or not w.current then return end
 if not E.ModuleEnabled('resources')then w:Hide();return end
 local page=w.current;local y=-4
 page:SetWidth(w.scroll:GetWidth())
 for _,row in ipairs(page.controls)do row.refresh()end
 local function applicable(row)return fieldVisible(row.field)end
 y=y-U.PlaceSectionResets(page.controls,page,page:GetWidth()-8,y,applicable)
 U.LayoutControlRows(page.controls,applicable,function(row,other,height)
  if row.sectionReset then return end
  row:ClearAllPoints();row:SetPoint('TOPLEFT',page,'TOPLEFT',6,y)
  if other then other:ClearAllPoints();other:SetPoint('TOPLEFT',page,'TOPLEFT',234,y)end
  y=y-height-2
 end,nil,false)
 local height=math.max(w.dock and 20 or 350,-y+8)
 if w.dock then w.scroll:SetHeight(height);w:SetHeight(62+height+(w.lane and 34 or 0))end
 page:SetHeight(height);w.content:SetHeight(height);w.range=w.dock and 0 or height-350
 w.bar:SetMinMaxValues(0,w.range);w.SetScroll(w.offset or 0)
 if w.range>0 then w.bar:Show()else w.bar:Hide()end
end
function E.OpenResourceSpellEffects(key)
 if InCombatLockdown()then return false,'Edit spell effects outside combat.'end
 if visible(details)then finishDetails(details,true);details:Hide()end
 return E.SpellEffects.Open(1,nil,key)
end
function E.OpenResourceDetails(kind,key,floating)
 if not floating and kind=='meter'and(key=='shield'or key=='lane_appearance')and E.SelectConfigSection then
  if details then details:Hide()end
  if E.SelectConfigSection('resources',key)then return end
 end
 local main=E.configWindow
 local arranging=E.Setup and E.Setup.layoutEditing
 local dock=not floating and not arranging and visible(main)and editor and main.pages[main.selectedTab]==editor.page and editor
 if dock and not visible(dock) and E.SelectConfigSection then E.SelectConfigSection('resources','layout')end
 if dock and not visible(dock)then dock=nil end
 local w=buildDetails()
 if w.resourceSnapshot and not floating then w:Hide()end
 positionDetails(w,dock);foregroundDetails(w)
 E.CPA.SetPanelAppearance(w,'window',floating and 1 or nil)
 if floating then
  w.resourceSnapshot=w.resourceSnapshot or E.CPA.Copy(E.Settings('resources'))
  if main then
   if not w.blocker then
    w.blocker=CreateFrame('Frame',nil,UIParent);w.blocker:EnableMouse(true)
    w.blocker:EnableMouseWheel(true);w.blocker:SetScript('OnMouseWheel',function()end)
   end
   w.blocker:SetAllPoints(main);w.blocker:SetFrameStrata('DIALOG');w.blocker:SetFrameLevel(w:GetFrameLevel()-1);w.blocker:Show()
  end
  w.apply:Show()
 else w.apply:Hide()end
 U.Tip(w.close,floating and 'Cancel changes and return to the preview.' or 'Close settings.')
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if E.HideSpellSearch then E.HideSpellSearch()end
 if ColorPickerFrame and ColorPickerFrame.IsShown and ColorPickerFrame:IsShown()then ColorPickerFrame:Hide()end
 local id=kind..':'..key;local page=w.pages[id]
 if not page then
  page=CreateFrame('Frame',nil,w.content);page:SetSize(352,350);page:SetPoint('TOPLEFT',w.content,'TOPLEFT',0,0)
  page.controls={};page.module='resources';page.refresh=E.RefreshResourceDetails
  for _,field in ipairs(detailFields(kind,key))do
   if field.type=='spelllist'and E.BuildResourceSpellPicker then E.BuildResourceSpellPicker(page,field)else U.Field(page,'resources',field)end
  end
  w.pages[id]=page
 end
 for _,p in pairs(w.pages)do p:Hide()end
 w.current=page;w.lane=kind=='lane'and key or nil;w.context=id;w.offset=0;page:Show()
 w.title:SetText(kind=='readout'and'Bottom readout'or kind=='status' and 'Status text' or kind=='lane'and'Bar settings'or(key=='lane_appearance'and'Widths, colors and backdrops'or(key=='layout'and'Group layout'or(key:gsub('^%l',string.upper)..' meter'))))
 local subtitle= floating and 'Apply to keep these changes.' or 'Changes apply live outside combat.'
 if kind=='lane'then
  local model=R().TimerLanes.GetLayout()
  for _,side in ipairs({'left','right'})do for _,item in ipairs(model[side].items)do
   if item.key==key and item.kind=='lane'then
    subtitle=sideName(model,side)..' · '..item.label
   end
  end end
 end
 w.subtitle:SetText(subtitle)
 if w.lane then w.move:Show()else w.move:Hide()end
 if dock then w:Show()else E.CPA.ShowArrangementPanel(w)end
 E.RefreshResourceDetails()
 if dock then
  dock.page.refresh()
  local _,_,_,_,y=dock:GetPoint()
  if main.ScrollTo then main.ScrollTo((dock.baseHeight or dock:GetHeight())-(y or 0)-24)end
 end
 return w
end
local function texture(parent,pool,i,level)
 level=level or -2
 parent.previewLayers=parent.previewLayers or{}
 local layer=parent.previewLayers[level]
 if not layer then
  local host=CreateFrame('Frame',nil,parent);host:SetAllPoints(parent);host:EnableMouse(false)
  host:SetFrameLevel(parent:GetFrameLevel()+level+4)
  layer={host=host,textures={},used=0};parent.previewLayers[level]=layer
 end
 local frameLevel=parent:GetFrameLevel()+level+4
 if layer.host:GetFrameLevel()~=frameLevel then layer.host:SetFrameLevel(frameLevel)end
 layer.used=layer.used+1
 local t=layer.textures[layer.used]
 if not t then
  t=layer.host:CreateTexture(nil,'ARTWORK');layer.textures[layer.used]=t;pool[#pool+1]=t
 end
 t.previewLevel=level
 t.previewItemKey=parent.paintingKey
 t.previewTintKind,t.previewTintOpacity=nil,nil
 t:SetAlpha(1)
 return t
end
local function finishPreview(panel)
 for _,layer in pairs(panel.previewLayers or{})do
  for i=layer.used+1,#layer.textures do layer.textures[i]:Hide()end
 end
end
local function previewPill(panel,count,item,x,y,width,height,from,to,col,opacity,level,tintKind)
 if to<=from then return count end
 if item.previewReverse then from,to=1-to,1-from end
 count=count+1;local t=texture(panel,panel.art,count,level)
 t.previewTintKind,t.previewTintOpacity=tintKind,opacity
 t:SetTexture(item.texture);t:SetTexCoord(from,to,0,1);t:ClearAllPoints()
 t:SetPoint('TOPLEFT',panel,'TOPLEFT',x-width/2+width*from,-y+height/2)
 t:SetSize(width*(to-from),height);t:SetVertexColor(col[1],col[2],col[3],opacity);t:Show()
 return count
end
local function stroke(parent,pool,start,x,y,curve,height,width,color,opacity,fraction,horizontal,level,previewX,from,meter,tintKind)
 local steps=40;local count=start
 local function point(t)
  local a=x+math.sin(math.pi*t)*curve;local b=y-(t-.5)*height
  if horizontal then return previewX+(t-.5)*height,y-(a-previewX)end
  return a,b
 end
 for i=1,steps do
  local t1=math.max(from or 0,(i-1)/steps);local t2=math.min(i/steps,fraction)
  if t2>t1 then
   count=count+1;local t=texture(parent,pool,count,level)
   t.previewTintKind,t.previewTintOpacity=tintKind,opacity
   local x1,y1=point(t1);local x2,y2=point(t2);local dx,dy=x2-x1,y2-y1
   local len=math.max(.001,math.sqrt(dx*dx+dy*dy));local nx,ny=dy/len*width/2,-dx/len*width/2
   if meter then
    if horizontal then nx,ny=0,-width/2 else nx,ny=-width/2,0 end
   end
   local l,r=math.min(x1,x2)-math.abs(nx),math.max(x1,x2)+math.abs(nx)
   local b,u=math.min(y1,y2)-math.abs(ny),math.max(y1,y2)+math.abs(ny)
   local function uv(a,z)local vx,vy=a-x1+nx,z-y1+ny;local det=2*nx*dy-2*ny*dx;return(vx*dy-vy*dx)/det,1-(2*nx*vy-2*ny*vx)/det end
   local a,b1=uv(l,b);local c,d=uv(l,u);local e,f=uv(r,b);local g,h=uv(r,u)
   t:SetTexture(meter and METER_LINE or LINE);t:SetTexCoord(a,b1,c,d,e,f,g,h);t:ClearAllPoints();t:SetPoint('TOPLEFT',parent,'TOPLEFT',l,-b)
   t:SetSize(math.max(.01,r-l),math.max(.01,u-b));t:SetVertexColor(color[1],color[2],color[3],opacity);t:Show()
  end
 end
 return count
end
local function eachPreviewRegion(panel,visit)
 for _,layer in pairs(panel.previewLayers or {})do
  for i=1,layer.used do visit(layer.textures[i])end
 end
 for _,label in ipairs(panel.readouts or {})do if label:IsShown()then visit(label)end end
 for _,icon in ipairs(panel.icons or {})do if icon:IsShown()then visit(icon)end end
 for _,number in pairs(panel.comboNumbers or {})do if number:IsShown()then visit(number)end end
end
local function focusPreview(editor,key)
 if editor.previewHoverKey==key then return end
 editor.previewHoverKey=key
 local function shade(region)
  if region:IsShown()then region:SetAlpha(key and region.previewItemKey~=key and .1 or 1)end
 end
 for _,panel in pairs(editor.panels)do eachPreviewRegion(panel,shade)end
end
local function clearPreviewHover(editor)
 editor:SetScript('OnUpdate',nil)
 local target=editor.previewHoverTarget
 if not target then return end
 local panel=target:GetParent()
 editor.previewHoverTarget=nil
 panel.selection:Hide()
 panel.moveTools:Hide()
 E.HideConfigTooltip(panel.moveTools)
 focusPreview(editor,nil)
end
local function deferPreviewClear(editor)
 local timeLeft=HOVER_GRACE
 editor:SetScript('OnUpdate',function(self,elapsed)
  timeLeft=timeLeft-elapsed
  if timeLeft<=0 then clearPreviewHover(self)end
 end)
end
local function stopPreviewMotion(editor)
 local motion=editor.motion
 motion:SetScript('OnUpdate',nil)
 local done=motion.finish
 motion.finish=nil
 if done then done()end
end
local function animatePreview(editor,duration,step,done)
 stopPreviewMotion(editor)
 local elapsed=0
 editor.motion.finish=function()step(1);if done then done()end end
 editor.motion:SetScript('OnUpdate',function(_,delta)
  elapsed=elapsed+delta
  if elapsed>=duration then stopPreviewMotion(editor)
  else step(elapsed/duration)end
 end)
 step(0)
end
local function fadePreviewItem(editor,panel,item,done)
 if not panel.previewRows[item.key]then done();return end
 clearPreviewHover(editor)
 animatePreview(editor,.12,function(progress)
  eachPreviewRegion(panel,function(region)
   if region.previewItemKey==item.key then region:SetAlpha(1-progress)end
  end)
 end,done)
end
local function movePreview(editor,previewBefore)
 local movers={}
 for _,panel in pairs(editor.panels)do
  eachPreviewRegion(panel,function(region)
   local key=region.previewItemKey
   local old=previewBefore[key]
   local new=panel.previewPositions[key]
   if old and new then
    if old.panel~=panel then movers[#movers+1]={region=region}
    else
     local offset=old.position-new
     if math.abs(offset)>.5 then
      local point,relative,relativePoint,x,y=region:GetPoint()
      movers[#movers+1]={region=region,point=point,relative=relative,relativePoint=relativePoint,x=x,y=y,
       dx=panel.horizontal and 0 or offset,dy=panel.horizontal and offset or 0}
     end
    end
   end
  end)
 end
 if #movers==0 then return end
 animatePreview(editor,.17,function(progress)
  local remaining=(1-progress)^2
  for _,item in ipairs(movers)do
   if item.point then
    local region=item.region
    region:ClearAllPoints()
    region:SetPoint(item.point,item.relative,item.relativePoint,item.x+item.dx*remaining,item.y+item.dy*remaining)
   else
    local hover=editor.previewHoverKey
    item.region:SetAlpha(progress*(hover and item.region.previewItemKey~=hover and .1 or 1))
   end
  end
 end)
end
local function rememberPreviewMove(editor)
 stopPreviewMotion(editor)
 local before={}
 for _,panel in pairs(editor.panels)do
  for key,position in pairs(panel.previewPositions)do before[key]={panel=panel,position=position}end
 end
 editor.previewBeforeMove=before
end
local function showPreviewTools(panel,target)
 local toolbar=panel.moveTools
 local row=panel.previewRows[target.previewKey]
 if not row then toolbar:Hide();return end
 if toolbar.row==row and toolbar:IsShown()then return end
 toolbar.row=row
 local x=math.max(TOOLS_WIDTH/2+6,math.min(panel:GetWidth()-TOOLS_WIDTH/2-6,row.previewX))
 toolbar:ClearAllPoints();toolbar:SetPoint('TOP',panel,'TOPLEFT',x,-panel.toolsTop)
 local offset=row.before.actionAvailable and 0 or 25
 for _,button in ipairs(toolbar.actions)do
  local control=row[button.action]
  local show=control.actionAvailable and (button.horizontal==nil or button.horizontal==panel.horizontal)
  if show then
   button:ClearAllPoints();button:SetPoint('TOPLEFT',toolbar,'TOPLEFT',offset,0)
   if button.action=='transfer'then
    local anchor=panel.moveMenuAnchor
    anchor:ClearAllPoints();anchor:SetPoint('TOPLEFT',panel,'TOPLEFT',x-TOOLS_WIDTH/2+offset,-panel.toolsTop)
   end
   offset=offset+25
   if control.iconDisabled then button:Disable()else button:Enable()end
   button:Show()
  else button:Hide()end
 end
 toolbar:Show()
end
local function previewTarget(panel,x,y,w,h,kind,key,label)
 if not panel.interactive then return end
 local i=panel.hitCount+1;panel.hitCount=i
 local b=panel.hits[i]
 if not b then
  b=CreateFrame('Button',nil,panel);panel.hits[i]=b
  b:SetFrameLevel(panel:GetFrameLevel()+12)
  local owner=panel:GetParent()
  b:SetScript('OnEnter',function(self)
   local previous=owner.previewHoverTarget
   if previous and previous:GetParent()~=panel then clearPreviewHover(owner)end
   owner:SetScript('OnUpdate',nil)
   owner.previewHoverTarget=self
   focusPreview(owner,self.previewKey)
   panel.selection:SetText(self.previewLabel);panel.selection:Show()
   showPreviewTools(panel,self)
  end)
  b:SetScript('OnLeave',function(self)
   if owner.previewHoverTarget==self then deferPreviewClear(owner)end
  end)
  b:SetScript('OnHide',function(self)
   if owner.previewHoverTarget==self then clearPreviewHover(owner)end
  end)
  b:SetScript('OnClick',function(self)
   clearPreviewHover(owner)
   if self.previewKind=='status'and E.SelectConfigSection and E.SelectConfigSection('resources','text')then return end
   E.OpenResourceDetails(self.previewKind,self.previewKey,true)
  end)
 end
 b.previewKind,b.previewKey,b.previewLabel=kind,key,label
 b:ClearAllPoints();b:SetPoint('CENTER',panel,'TOPLEFT',x,-y)
 b:SetSize(math.max(4,w),math.max(4,h));b:Show()
end
local function previewReadoutHeight(model,item)
 local text=(item.placeholder or model.showStatus and item.showStatus~=false)and item.statusText
 if not text or model.predictionOpacity~=nil then return 0 end
 local size=item.previewTextSize and math.max(5,math.min(18,item.previewTextSize*.55))or 7
 local _,breaks=text:gsub('\n','')
 return math.ceil((size+2)*(breaks+1)+2),size
end
local function previewTextWidth(label,text,fontSize)
 local measured=label.GetStringWidth and label:GetStringWidth()or 0
 local longest=0
 text=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
 for line in (text..'\n'):gmatch('(.-)\n')do
  longest=math.max(longest,#line)
 end
 return math.max(12,math.ceil(math.max(measured,longest*fontSize*.66)+4))
end
local function previewIconPath(model,item)
 if model.predictionOpacity~=nil then return end
 return item.icons and item.icons[1] or item.showIcon and item.icon
end
local function placePreviewIcon(x,y,occupied,size)
 local left,right=x-size/2,x+size/2
 local previous
 repeat
  previous=y
  for _,box in ipairs(occupied)do
   if right+PREVIEW_ICON_GAP>box.left and left<box.right+PREVIEW_ICON_GAP
      and y+size+PREVIEW_ICON_GAP>box.top and y<box.bottom+PREVIEW_ICON_GAP then
    y=box.bottom+PREVIEW_ICON_GAP
   end
  end
 until previous==y
 occupied[#occupied+1]={left=left,right=right,top=y,bottom=y+size}
 return y
end
local function fitPreviewItems(items,scale,available)
 local visible,positions={},{}
 for index,item in ipairs(items)do
  if item.previewVisible~=false then
   visible[#visible+1]=item;positions[item]=index
  end
 end
 table.sort(visible,function(a,b)
  if a.position==b.position then return positions[a]<positions[b]end
  return a.position<b.position
 end)
 local gap=math.min(9,available/(2*math.max(1,#visible-1)))
 local function place(factor)
  local left,right=math.huge,-math.huge
  local previous,previousX,previousHalf
  for _,item in ipairs(visible)do
   local x=item.position*factor
   local half=item.width*factor/2
   if item.tickerGain then half=math.max(half,(PREVIEW_ICON+3)/2+(item.iconRingWidth or 0)*factor)end
   if previous then
    local bend=math.max(0,(previous.curve-item.curve)*16)
    x=math.max(x,previousX+previousHalf+half+bend*factor+gap)
   end
   local curve=item.curve*16*factor
   left=math.min(left,x-half+math.min(0,curve))
   right=math.max(right,x+half+math.max(0,curve))
   positions[item]=x
   previous,previousX,previousHalf=item,x,half
  end
  return left,right
 end
 local left,right=place(scale)
 if right-left>available then
  local lower,upper=0,scale
  for _=1,10 do
   local trial=(lower+upper)/2
   left,right=place(trial)
   if right-left>available then upper=trial else lower=trial end
  end
  scale=lower
  left,right=place(scale)
 end
 return scale,(left+right)/2,positions
end
local function draw(panel,items,model)
 panel.previewCenters=panel.previewCenters or{}
 wipe(panel.previewCenters)
 panel.previewReadoutEdge,panel.previewScale=nil,nil
 panel.hits=panel.hits or{};panel.hitCount=0
 for _,hit in ipairs(panel.hits)do hit:Hide()end
 local previewX=panel.previewX or PREVIEW_X
 local previewTop=panel.previewTop or PREVIEW_TOP
 local rowTop=panel.previewBottom or (panel.interactive and EDITOR_PREVIEW_BOTTOM or ROW_TOP)
 for _,layer in pairs(panel.previewLayers or{})do layer.used=0 end
 for _,number in pairs(panel.comboNumbers or{})do number:Hide()end
 local combo=E.Resources.ComboPoints
 local low,high=math.huge,-math.huge;local maxHeight=0
 local readoutSpace=PREVIEW_READOUT_SPACE
 for _,item in ipairs(items)do
  if item.previewVisible~=false then
   low=math.min(low,item.position-item.width/2+math.min(0,item.curve*16))
   high=math.max(high,item.position+item.width/2+math.max(0,item.curve*16))
   local height=item.height or item.width
   if item.combo and item.comboStyle~=combo.numberStyle then
    height=item.width*5/3+4*(item.comboSpacing or 0)*math.max(1,math.abs(item.curve)*16*math.pi/math.max(1,model.span))
   end
   maxHeight=math.max(maxHeight,height)
   local badgeSize=item.key=='health'and model.previewBadgeSize or PREVIEW_ICON+3
   local badge=previewIconPath(model,item)and badgeSize or 0
   readoutSpace=math.max(readoutSpace,previewReadoutHeight(model,item)+badge+6)
  end
 end
 local span=model.span or 171;local padding=model.padding or 4
 if low==math.huge then
  panel.previewMidY=(previewTop+rowTop)/2
  for _,label in ipairs(panel.readouts or{})do label.previewMeter=nil;label:Hide()end
  for _,icon in ipairs(panel.icons or{})do icon:Hide()end
  finishPreview(panel);return rowTop
 end
 local previewSpan=math.max(1,rowTop-previewTop-readoutSpace)
 local previewY=previewTop+previewSpan/2
 panel.previewMidY=previewY
 local available=model.horizontal and previewSpan or panel.previewWidth or 260
 local zoom=panel.interactive and .90 or .75
 local scale=math.min(zoom,available/math.max(1,high-low),previewSpan/math.max(1,span+2*padding+maxHeight))
 local center=(low+high)/2*scale
 local displayPositions
 if panel.interactive then scale,center,displayPositions=fitPreviewItems(items,scale,available)end
 panel.previewScale=scale
 local count=0
 panel.readouts=panel.readouts or{};panel.icons=panel.icons or{}
 for _,label in ipairs(panel.readouts)do label.previewMeter=nil;label:Hide()end
 for _,icon in ipairs(panel.icons)do icon:Hide()end
 local readoutCount=0
 local iconRequests,occupied={},{}
 for _,item in ipairs(items)do
  local position=displayPositions and displayPositions[item] or item.position*scale
  local x=previewX+position-center;local curve=item.curve*16*scale
  panel.previewCenters[item.key]=model.horizontal and previewX or x
  if panel.interactive then
   if item.previewVisible~=false then panel.previewPositions[item.key]=x end
  end
  panel.paintingKey=item.key
  local col=item.enabled and item.color or{.28,.32,.37};local opacity=item.enabled and(item.opacity or 1)or .5
  local tintKind=not item.previewShieldOnly and item.enabled and item.key or nil
  if item.previewRoute then opacity=opacity*.65 end
  if item.previewVisible~=false then
  if item.kind=='meter'and item.continuous then
   local width=math.max(.5,item.width*scale*.91)
   local height=(span+2*padding)*scale
   local fraction=item.previewFraction or .72
   local background=item.previewBackdrop or{.12,.16,.18,.5}
   count=stroke(panel,panel.art,count,x,previewY,curve,height,width,background,background[4]or opacity,1,model.horizontal,-3,previewX,nil,true)
   local function ribbon(offset,thickness,color,alpha,first,last,level,kind)
    if item.previewReverse then first,last=1-last,1-first end
    count=stroke(panel,panel.art,count,x+offset,previewY,curve,height,thickness,color,alpha,last,model.horizontal,level,previewX,first,true,kind)
   end
   ribbon(0,width,col,opacity,0,fraction,-2,tintKind)
   if model.predictionOpacity and model.predictionOpacity>0 then
    ribbon(0,width,col,opacity*model.predictionOpacity,fraction,.92,-1,tintKind)
   elseif item.mergeMode then
    local rim=width*math.min(.5,(item.shellThickness or 15)/100)
    for _,side in ipairs({-1,1})do
     if rim>0 then ribbon(side*(width-rim)/2,rim,item.shieldColor,item.shieldOpacity or opacity,0,.25,-1,'shield')end
    end
   end
  elseif item.kind=='meter'then
   for i=1,item.segments do
    local at=(i-1)/math.max(1,item.segments-1)
    local xx=x+math.sin(math.pi*at)*curve;local yy=previewY+(at-.5)*span*scale
    if model.horizontal then xx,yy=previewX+(at-.5)*span*scale,previewY-(xx-previewX)end
    -- Scale the whole group uniformly; independent minimum pill sizes made
    -- narrow layouts overlap their neighboring timer lanes in this preview.
    local width,height=math.max(.5,item.width*scale),math.max(.5,item.height*scale*(item.previewFraction and 1 or .75));if model.horizontal then width,height=height,width end
    local rank=model.horizontal and i-1 or item.segments-i
    if item.previewReverse then rank=item.segments-1-rank end
    local fraction=item.previewFraction or .72
    local hp=math.max(0,math.min(1,item.segments*fraction-rank))
    if item.key~='shield'or model.predictionOpacity~=nil or item.previewFraction or item.mergeMode then
     local background=item.previewBackdrop or {.12,.16,.18,.65}
     count=previewPill(panel,count,item,xx,yy,width,height,0,1,background,background[4]or opacity,-3)
    end
    if model.predictionOpacity~=nil then
     count=previewPill(panel,count,item,xx,yy,width,height,0,hp,col,opacity,-2,tintKind)
     local predicted=math.max(0,math.min(1,item.segments*.92-rank))
     if model.predictionOpacity>0 then
      count=previewPill(panel,count,item,xx,yy,width,height,hp,predicted,col,opacity*model.predictionOpacity,-1,tintKind)
     end
    elseif item.mergeMode then
     local shield=math.max(0,math.min(1,item.segments*.25-rank))
     count=previewPill(panel,count,item,xx,yy,width,height,0,hp,col,opacity,-2,tintKind)
     if shield>0 then
      count=previewPill(panel,count,item,xx,yy,width,height,0,shield,item.shieldColor,item.enabled and(item.shieldOpacity or opacity)or .5,-1,'shield')
      local fraction=math.max(.05,math.min(.5,(item.shellThickness or 15)/100))
      if fraction<.5 then
       local inset=math.min(width,height)*fraction
       local iw,ih=math.max(.1,width-2*inset),math.max(.1,height-2*inset)
       local upto=math.max(0,math.min(1,(math.min(hp,shield)*width-inset)/iw))
       count=previewPill(panel,count,item,xx,yy,iw,ih,0,upto,col,opacity,0,tintKind)
      end
     end
    else count=previewPill(panel,count,item,xx,yy,width,height,0,item.previewFraction and hp or 1,col,opacity,nil,tintKind)end
   end
  elseif item.combo and item.comboStyle==combo.numberStyle then
   local length=(span+2*padding)*scale
   local size=math.min((item.comboSize or item.width)*scale,length,(item.comboSpan or span)*scale)
   local xx,yy=x+curve,previewY
   if model.horizontal then xx,yy=previewX,previewY-(xx-previewX)end
   panel.comboNumbers=panel.comboNumbers or{}
   local cell=panel.comboNumbers[item.key]
   if not cell then cell=combo.CreateCell(panel);panel.comboNumbers[item.key]=cell end
   cell:SetFrameLevel(panel:GetFrameLevel()+4)
   cell:ClearAllPoints();cell:SetPoint('CENTER',panel,'TOPLEFT',xx,-yy)
   cell:SetAlpha(1)
   local color=item.previewEntry and item.previewEntry.color or item.comboColor
   combo.PaintNumber(cell,size,combo.Get(nil,true).points,color,item.comboEmptyColor,1,0,scale,opacity*(item.fillOpacity or model.fillOpacity))
   cell:Show()
   previewTarget(panel,xx,yy,math.max(4,size),math.max(4,size),item.kind,item.key,item.label)
  elseif item.combo then
   local native=item.comboStyle==1
   local length=(span+2*padding)*scale
   local meterLength=(item.comboSpan or span)*scale
   local size,pitch=combo.PointLayout((item.comboSize or item.width)*scale,math.min(length,meterLength),
    item.comboStyle,model.horizontal,item.comboCompact,(item.comboSpacing or 0)*scale)
   local curveSpan=model.segmentSteps==0 and length or span*scale
   local fillSize=not native and combo.CustomCircleFillSize(size,scale)
   local points=combo.Get(nil,true).points
   for i=1,5 do
    local along=(i-3)*pitch
    local cross=combo.PointBend(along,curveSpan,curve)
    local xx=x+cross;local yy=previewY-along
    if model.horizontal then xx,yy=previewX+along,previewY-(xx-previewX)end
    previewTarget(panel,xx,yy,math.max(4,size),math.max(4,size),item.kind,item.key,item.label)
    if not native then
     count=count+1
     local border=texture(panel,panel.art,count,-3)
     combo.StyleCustomCircleBorder(border,opacity)
     border:ClearAllPoints();border:SetPoint('CENTER',panel,'TOPLEFT',xx,-yy)
     border:SetSize(size,size);border:Show()
    end
    local function point(ready)
     count=count+1;local t=texture(panel,panel.art,count,ready and-1 or-2)
     t:SetTexture(native and [[Interface\ComboFrame\ComboPoint]]or [[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]])
     t:ClearAllPoints()
     local width,height,dx,dy
     if native then width,height,dx,dy=combo.NativeArtBounds(size,ready)
     else width,height,dx,dy=fillSize,fillSize,-fillSize/2,fillSize/2 end
     t:SetPoint('TOPLEFT',panel,'TOPLEFT',xx+dx,-yy+dy)
     t:SetSize(width,height)
     if native then t:SetTexCoord(ready and .375 or 0,ready and .5625 or .375,0,1);t:SetVertexColor(1,1,1,opacity)
     else local c=ready and item.comboColor or item.comboEmptyColor;t:SetTexCoord(0,1,0,1);t:SetVertexColor(c[1],c[2],c[3],opacity)end
     t:Show()
    end
    point(false);if i<=points then point(true)end
   end
  elseif item.showBar==true or item.showBar~=false and not item.iconRingWidth then
   count=stroke(panel,panel.art,count,x,previewY,curve,(span+2*padding)*scale,math.max(.5,item.width*scale),item.background or model.background,item.backgroundOpacity or model.backgroundOpacity,1,model.horizontal,-3,previewX)
   count=stroke(panel,panel.art,count,x,previewY,curve,(span+2*padding)*scale,math.max(.5,item.width*scale),col,opacity*(item.fillOpacity or model.fillOpacity),item.placeholder and .36 or item.enabled and .65 or .12,model.horizontal,-2,previewX)
  end
  local extent=(span+2*padding)*scale
  for i=1,9 do
   local t=(i-.5)/9
   local hitX=x+math.sin(math.pi*t)*curve;local hitY=previewY+(t-.5)*extent
   local cross=math.max(4,item.width*scale*.91)
   if model.horizontal then previewTarget(panel,previewX+(t-.5)*extent,previewY-(hitX-previewX),extent/9,cross,item.kind,item.key,item.label)
   else previewTarget(panel,hitX,hitY,cross,extent/9,item.kind,item.key,item.label)end
  end
  local endDistance=span/2+(item.kind=='meter'and item.height*(item.previewFraction and .5 or .375)or padding)
  local endX,endY=x,previewY+endDistance*scale
  if model.horizontal then endX,endY=previewX-endDistance*scale,previewY-(x-previewX)end
  local stackBottom=model.horizontal and endY+math.max(0,-curve)+item.width*scale/2 or endY
  panel.previewReadoutEdge=math.max(panel.previewReadoutEdge or stackBottom,stackBottom)
  local textHeight,fontSize=previewReadoutHeight(model,item)
  if textHeight>0 then
   readoutCount=readoutCount+1;local label=panel.readouts[readoutCount]
   if not label then label=U.Text(panel,'',0,0,7,PREVIEW_LABEL_WIDTH);panel.readouts[readoutCount]=label;label:SetJustifyH('CENTER')end
   U.Font(label,fontSize,item.previewTextOutline)
   if label.SetWordWrap then label:SetWordWrap(false)end
   label:SetWidth(panel:GetWidth())
   label:SetText(item.statusText)
   local width=previewTextWidth(label,item.statusText,fontSize)
   label:SetWidth(width)
   label:ClearAllPoints()
   if model.horizontal then label:SetPoint('TOPRIGHT',panel,'TOPLEFT',endX-3,-endY+fontSize/2)else label:SetPoint('TOP',panel,'TOPLEFT',endX,-endY-2)end
   local color=item.previewTextColor or col
   label.previewMeter=item.kind=='meter'and item or nil
   label:SetTextColor(color[1],color[2],color[3],color[4]or 1);label:SetHeight(textHeight);label.previewItemKey=item.key
   label:SetAlpha(1);label:Show()
   local left=model.horizontal and endX-3-width or endX-width/2
   local top=model.horizontal and endY-fontSize/2 or endY+2
   panel.previewReadoutEdge=math.max(panel.previewReadoutEdge,top+textHeight)
   occupied[#occupied+1]={left=left,right=left+width,top=top,bottom=top+textHeight}
   local kind=item.placeholder and 'lane' or 'status'
   previewTarget(panel,left+width/2,top+textHeight/2,width+4,textHeight+2,kind,item.key,
    item.placeholder and item.label or item.label..' status text')
  end
  local path=previewIconPath(model,item)
  if path then
   local y=endY+textHeight+PREVIEW_ICON_GAP
   if model.horizontal then y=math.max(y,previewTop+previewSpan+PREVIEW_ICON_GAP)end
   local size=item.key=='health'and model.previewBadgeSize or math.max(PREVIEW_ICON-2,math.min(PREVIEW_ICON+3,item.width*scale))
   local width=item.iconRingWidth and item.iconRingWidth*scale or 0
   local iconX=endX
   if item.tickerGain then
    iconX=model.horizontal and previewX or x+curve
    y=(model.horizontal and previewY-(x+curve-previewX)or previewY)-(size+2*width)/2
   end
   iconRequests[#iconRequests+1]={x=iconX,y=y,path=path,color=item.iconColors and item.iconColors[1],key=item.key,size=size,
    label=item.label,ringWidth=width,ringColor=item.color,ringProgress=item.iconRingProgress,tickerGain=item.tickerGain,
    tickerFill=item.tickerFill,tickerArt=item.tickerArt,
    background=item.background or model.background,backdropOpacity=item.backgroundOpacity or model.backgroundOpacity}
  end
  end
 end
 panel.paintingKey=nil
 -- Keep icons centered on their own endpoints and stagger crowded samples.
 for i,request in ipairs(iconRequests)do
  local icon=panel.icons[i]
  local width=request.ringWidth
  local size=request.size+2*width
  local y=request.tickerGain and request.y or placePreviewIcon(request.x,request.y,occupied,size)
  if not panel.previewBottom or y>=0 and y+size<=panel.previewBottom
     and request.x-size/2>=0 and request.x+size/2<=panel:GetWidth()then
   if not icon then
    icon=CreateFrame('Frame',nil,panel);panel.icons[i]=icon
    icon:SetFrameLevel(panel:GetFrameLevel()+6)
    icon.back=icon:CreateTexture(nil,'BACKGROUND');icon.back:SetAllPoints(icon)
    icon.back:SetTexture(R().ResourceIconBadge or [[Interface\AddOns\EpochModsStormscion\Media\CPA\Circle.tga]])
    icon.back:SetVertexColor(.12,.15,.18,.95)
    icon.art=icon:CreateTexture(nil,'ARTWORK');icon.art:SetPoint('CENTER',icon,'CENTER')
   end
   local color=request.color
   local lanes=R().TimerLanes
   if request.tickerFill then
    icon.back:Hide();icon.art:Hide()
    local c=request.ringColor
    lanes.PaintTickerFill(icon,size,request.ringProgress,c[1],c[2],c[3],1,request.tickerGain,1,request.tickerArt and request.path)
   elseif request.tickerGain and not request.tickerArt and lanes.PaintTickerFace then
    icon.back:Hide();icon.art:Hide();R().HideResourceIcon(icon)
    local c=request.ringColor
    lanes.PaintTickerFace(icon,request.size,request.tickerGain,1,c[1],c[2],c[3])
   elseif not color and R().PaintResourceIcon then
    if lanes.HideTickerFace then lanes.HideTickerFace(icon)end
    icon.back:Hide();icon.art:Hide()
    R().PaintResourceIcon(icon,request.path,request.size,width)
   else
    if lanes.HideTickerFace then lanes.HideTickerFace(icon)end
    if R().HideResourceIcon then R().HideResourceIcon(icon)end
    if icon.previewPath~=request.path or icon.previewSquare~=not not color then
     icon.art:SetTexture(color and WHITE or request.path);icon.art:SetTexCoord(0,1,0,1)
     icon.previewPath,icon.previewSquare=request.path,not not color
    end
    icon.art:Show()
    if color then
     icon.back:Hide();icon.art:SetSize(size,size);icon.art:SetVertexColor(unpack(color))
    else
     icon.back:Show();icon.art:SetSize(size*.66,size*.66);icon.art:SetVertexColor(1,1,1,1)
    end
   end
   if not request.tickerFill and width>0 and lanes.PaintDurationRing then
    local c=request.ringColor
    lanes.PaintDurationRing(icon,request.size,width,request.ringProgress,c[1],c[2],c[3],request.background,request.backdropOpacity)
   elseif lanes.HideDurationRing then lanes.HideDurationRing(icon)end
   icon:SetSize(size,size);icon:ClearAllPoints();icon:SetPoint('TOP',panel,'TOPLEFT',request.x,-y);icon.previewItemKey=request.key
   icon:SetAlpha(1)
   icon:Show()
   panel.previewReadoutEdge=math.max(panel.previewReadoutEdge or y+size,y+size)
   local status=request.key=='health'
   previewTarget(panel,request.x,y+size/2,size,size,status and 'status'or 'lane',request.key,
    status and 'Resource status icons' or request.label)
  end
  if not request.tickerGain then rowTop=math.max(rowTop,math.ceil(y+size+8))end
 end
 finishPreview(panel)
 return rowTop
end
local bottomPreview
function E.RenderResourceConfigSample(view,mode)
 local resources=R();local lanes=resources and resources.TimerLanes
 if not(lanes and lanes.GetLayout)then return false end
 samples[view]=true
 local sample=view.resourceLayoutSample
 if not sample then
  sample=CreateFrame('Frame',nil,view);sample:SetAllPoints(view);sample.panels={};view.resourceLayoutSample=sample
  for i=1,2 do
   local panel=CreateFrame('Frame',nil,sample);panel.art={};sample.panels[i]=panel
  end
 end
 local model=lanes.GetLayout(true)
 for _,panel in ipairs(sample.panels)do for _,button in ipairs(panel.bottomPool or{})do button:Hide()end end
 local width=(view:GetWidth()-16)/2;local height=view:GetHeight()-4
 if mode=='text'then
  model.previewBadgeSize=24
 elseif mode then
  local cfg=resources.GetSettings()
  local isolated
  for _,side in ipairs({'left','right'})do
   for _,item in ipairs(model[side].items)do
    if item.enabled~=false and item.previewVisible~=false and item.kind=='meter'and (mode=='healing'and item.key=='health'
       or mode=='shield'and (item.key=='shield'or item.key=='health'and item.mergeMode))then
     isolated=item;break
    end
   end
   if isolated then break end
  end
  if not isolated then sample:Hide();return false end
  if mode=='healing'then
   local opacity=math.max(0,math.min(100,tonumber(cfg.healPredictionOpacity)or 35))
   model.predictionOpacity=cfg.healPrediction==false and 0 or opacity/100
  elseif isolated.mergeMode then
   local shield=cfg.shield
   -- Keep a neutral interior so shell thickness is visible at every setting.
   isolated.color={.10,.12,.15}
   isolated.icons=nil;isolated.iconColors=nil
   isolated.previewShieldOnly=true;isolated.previewValue='635';isolated.showStatus=not shield.hideText
   lanes.UpdatePreviewMeterReadout(isolated,cfg)
   model.showStatus=isolated.showStatus
  end
  local panel=sample.panels[1]
  panel:ClearAllPoints();panel:SetPoint('TOPLEFT',sample,'TOPLEFT',8,-2);panel:SetSize(width*2,height)
  panel.previewX,panel.previewTop,panel.previewBottom,panel.previewWidth=width,6,height-2,width*2-26
  draw(panel,{isolated},model);panel:Show();sample.panels[2]:Hide();sample:Show();return true
 end
 local hasBottom=not mode and (#(model.left.readouts or{})>0 or #(model.right.readouts or{})>0)
 local bottomScale=hasBottom and math.min(1,math.max(1,math.floor(height*.4))/lanes.ReadoutMaxDepth)
 for i,side in ipairs({'left','right'})do
  local panel=sample.panels[i]
  panel:SetSize(width,height);panel:ClearAllPoints();panel:SetPoint('TOPLEFT',sample,'TOPLEFT',8+(i-1)*width,-2)
  panel.previewX,panel.previewTop,panel.previewBottom,panel.previewWidth=width/2,6,height-2,width-26
  local group=model[side]
  if bottomScale then panel.previewBottom=height-math.ceil(lanes.ReadoutMaxDepth*bottomScale)-4 end
  local top=draw(panel,group.items,model)
  if bottomScale and #(group.readouts or{})>0 then bottomPreview(panel,group,top,model,bottomScale)end
  panel:Show()
 end
 sample:Show();return true
end
local function preparePreview(group,lanes)
 for _,item in ipairs(group.items)do
  if item.kind=='lane'and item.enabled and lanes.GetItems then
   if item.previewRoute then item.previewVisible=true end
   local items=lanes.GetItems(item.key)
   local first=item.previewEntry or items and items[1]
   if not first then
    item.previewVisible=true;item.placeholder=true;item.statusText='–'
    item.color={.69,.71,.75}
   end
  end
 end
end
local function sendBar(anchor,key,side,page)
 local L=R().TimerLanes;local destination=side=='left'and'right'or'left'
 local targets=L.AddTargets(destination);local choices={}
 local inactive=R().GetSettings().lanes[key..'Source']==1
 for _,target in ipairs(targets)do if inactive or(target.count or 0)<(target.max or 5)then choices[#choices+1]={value=target.key,label=target.label,glyph='segment'}end end
 local function move(kind)
  rememberPreviewMove(editor);status(L.SendLane(key,destination,kind));page.refresh()
 end
 if #choices==1 then move(choices[1].value)
 elseif #choices>1 then E.ResourceChoiceMenu(anchor,choices,nil,move)
 else status(false,'Turn off one of the active bars on the other side first.')end
end
function E.ChooseReadoutAnchor(key)
 local L=R().TimerLanes;local model=L.GetLayout(true);local options={}
 for _,side in ipairs({'left','right'})do
  for _,item in ipairs(model[side].items)do
   if item.enabled and not item.controlOnly then
    options[#options+1]={value=item.key,label=sideName(model,side)..' · '..item.label,glyph=item.kind=='meter'and'segment'or'bar'}
   end
  end
 end
 if #options==0 then return false,'Add a bar first. This position can stay on its own.'end
 E.ResourceChoiceMenu(details.title or details,options,nil,function(anchor)
  status(L.SetReadoutAnchor(key,anchor));E.RefreshResourceEditor()
 end)
 return true
end
bottomPreview=function(panel,group,top,model,scaleLimit)
 local L=R().TimerLanes;local c=L.GetSettings()
 local pool=panel.bottomPool or{};panel.bottomPool=pool
 local rows=group.readouts or{}
 L.CenterReadoutRow(rows)
 local mid=panel:GetWidth()/2
 local scale=scaleLimit or 1
 local edge=panel.previewReadoutEdge or top
 for _,row in ipairs(rows)do
  local anchor=row.anchor and panel.previewCenters and panel.previewCenters[row.anchor]
  row.fixed=anchor~=nil or row.offset~=nil;row.rightLimits={}
  local offset=anchor and (model.horizontal and 0 or (anchor-mid)/scale)
   or row.offset and row.offset*(panel.previewScale or scale)/scale or row.defaultOffset
  row.wanted=math.floor(offset+.5)
 end
 local placed={}
 L.ArrangeReadoutRow(rows,placed,1)
 local lo,hi=0,0
 for _,row in ipairs(placed)do lo=math.min(lo,row.center-row.size/2);hi=math.max(hi,row.center+row.size/2)end
 scale=math.min(scale,math.max(1,panel:GetWidth()-20)/math.max(1,hi-lo))
 mid=math.max(10-lo*scale,math.min(mid,panel:GetWidth()-10-hi*scale))
 local height=0
 for i,row in ipairs(rows)do
  local b=pool[i]
  if not b then
   b=CreateFrame('Button',nil,panel);pool[i]=b
   if panel.interactive then
    b:SetScript('OnClick',function(self)E.OpenResourceDetails('readout',self.key,true)end)
    U.Tip(b,'Edit this bottom readout. Attach it to a bar or keep it independent.')
   else b:EnableMouse(false)end
  end
  b.key=row.key
  local size=row.size*scale
  local pos=mid+row.center*scale
  local centerY=edge+L.ReadoutDrop(row)*scale
  b:SetSize(size,size);b:ClearAllPoints();b:SetPoint('CENTER',panel,'TOPLEFT',pos,-centerY)
  height=math.max(height,centerY+size/2+4-top)
  local icon=c[row.key..'IconMode']==3 and L.CustomIcon(c,row.key,row.icon)or row.icon
  L.PaintBottomReadout(b,c,row.key,size,icon,row.color,row.gain~=nil,.65,8,row.gain,1,1)
  b:SetAlpha(row.enabled and 1 or .3);b:Show()
 end
 for i=#rows+1,#pool do pool[i]:Hide()end
 return height
end
local function createPreviewTools(panel,editor)
 local toolbar=CreateFrame('Frame',nil,panel)
 toolbar:SetSize(TOOLS_WIDTH,ROW_HEIGHT)
 toolbar:SetFrameLevel(panel:GetFrameLevel()+13)
 toolbar:EnableMouse(true)
 if toolbar.SetHitRectInsets then toolbar:SetHitRectInsets(-6,-6,-8,-4)end
 local function keepOpen()editor:SetScript('OnUpdate',nil)end
 local function leaveToolbar()
  if editor.previewHoverTarget and editor.previewHoverTarget:GetParent()==panel then deferPreviewClear(editor)end
 end
 toolbar:SetScript('OnEnter',keepOpen)
 toolbar:SetScript('OnLeave',leaveToolbar)
 toolbar.actions={}
 local function add(action,label,icon,horizontal)
  local button=U.IconButton(toolbar,label,icon,nil,ACTION_WIDTH,ROW_HEIGHT)
  button.action,button.horizontal=action,horizontal
  local enter,leave=button:GetScript('OnEnter'),button:GetScript('OnLeave')
  button:SetScript('OnEnter',function(self)keepOpen();enter(self)end)
  button:SetScript('OnLeave',function(self)leave(self);leaveToolbar()end)
  button:SetScript('OnClick',function(self)
   local handler=toolbar.row[action]:GetScript('OnClick')
   if handler then handler(action=='transfer' and panel.moveMenuAnchor or self)end
  end)
  toolbar.actions[#toolbar.actions+1]=button
 end
 add('before','Move bar left','left',false)
 add('after','Move bar right','right',false)
 add('before','Move bar down','down',true)
 add('after','Move bar up','up',true)
 add('transfer','Move to the other side','transfer')
 add('remove','Remove from layout','remove')
 toolbar:Hide()
 return toolbar
end
function E.CreateResourceLayoutEditor(page)
 if not R()or not R().TimerLanes or not R().TimerLanes.GetLayout then return end
 local box=CreateFrame('Frame',nil,page);editor=box;box:SetSize(704,374);box.page=page;box.panels={}
 box.motion=CreateFrame('Frame',nil,box)
 box:SetScript('OnHide',function(self)clearPreviewHover(self);stopPreviewMotion(self)end)
 U.Text(box,'Layout',0,-2,12,250):SetHeight(18)
 U.Divider(box,'TOP',-19,0,.72)
 U.Text(box,'Click to edit. Hover to move or remove.',0,-23,9,700):SetHeight(15)
 for index,side in ipairs({'left','right'})do
  local panel=CreateFrame('Frame',nil,box);box.panels[side]=panel;panel:SetSize(344,280)
  panel:SetPoint('TOPLEFT',box,'TOPLEFT',(index-1)*360,-43);panel.art={};panel.rows={};panel.interactive=true
  E.CPA.SetPanelAppearance(panel,'inset',.7)
  panel.title=U.Text(panel,side=='left'and'Left side'or'Right side',8,-5,10,74);panel.title:SetHeight(16)
  panel.selection=U.Text(panel,'',86,-5,10,246);panel.selection:SetHeight(16)
  panel.selection:SetTextColor(.95,.83,.59);panel.selection:Hide()
  if panel.selection.SetWordWrap then panel.selection:SetWordWrap(false)end
  panel.previewWidth=238;panel.previewCenters={};panel.previewPositions={};panel.previewRows={}
  panel.moveMenuAnchor=CreateFrame('Frame',nil,panel);panel.moveMenuAnchor:SetSize(ACTION_WIDTH,ROW_HEIGHT)
  panel.moveTools=createPreviewTools(panel,box)
  local function addSegment(anchor,all)
   local options={};local cfg=R().GetSettings()
   local L=R().TimerLanes
   for _,kind in ipairs({'health','mana','shield'})do
    if (all or kind~='shield'or L.TimerSuggested(5))and cfg[kind]and cfg[kind].enabled==false then
     options[#options+1]={value=kind,label=({health='Health',mana=R().PowerLabel and R().PowerLabel()or'Power',shield='Shield'})[kind],glyph='segment',
      hint=({health='Your current health and incoming healing.',mana='Uses your active power. Druids can also show stored mana.',shield='Show the remaining absorb amount.'})[kind],
      color=({health={.2,1,.2},mana={.2,.5,1},shield={1,.8,.1}})[kind]}
    end
   end
   if UnitClass and select(2,UnitClass('player'))=='DRUID'and (not cfg.mana.enabled or cfg.druidManaReadout==false or cfg.mana.textEnabled==false)then
    options[#options+1]={value='storedMana',label='Stored mana in forms',icon=[[Interface\Icons\Spell_Nature_ManaRegenTotem]],hint='Show mana below active energy or rage in forms.'}
   end
   if not all and not L.TimerSuggested(5)and not cfg.shield.enabled then options[#options+1]={value='all',label='Show all',hint='Include shield tracking.'}end
   E.ResourceChoiceMenu(anchor,options,nil,function(kind)
    if kind=='all'then addSegment(anchor,true);return end
    if kind=='storedMana'then
     cfg.druidActivePower=true;cfg.druidManaReadout=true;cfg.mana.textEnabled=true;kind='mana'
     if cfg.mana.enabled then status(R().ApplySettings());page.refresh();return end
    end
    status(L.SetSegmentEnabled(kind,true,side));page.refresh()
   end)
  end
  local function addBar(anchor,bottom)
   local L=R().TimerLanes
   local choices={}
   for _,target in ipairs(L.AddTargets(side))do
    if target.count<target.max then
     choices[#choices+1]={value=target.key,label=target.label,glyph=target.independent and'bar'or'segment'}
    end
   end
   local function chooseBar(kind,all)
    local options=L.TimerChoices(bottom,all)
    local H=R().HorizontalTimers
    if not bottom and H and H.ResourceOwner then
     for _,choice in ipairs(options)do
      if H.ResourceOwner(choice.value)then
       choice.label=choice.label..' · Existing'
       choice.hint='Use this timer’s existing Resources bar and open its settings.'
      end
     end
    end
    E.ResourceChoiceMenu(anchor,options,nil,function(source)
     if source=='more'then chooseBar(kind,not all);return end
     local ok,key
     local existing=H and H.ResourceOwner and H.ResourceOwner(source)
     if bottom then ok,key=L.AddReadout(side,source)
     elseif H and H.PlaceInResources and(source==2 or source==9 or source==10)then ok,key=H.PlaceInResources(source,side,kind)
     else ok,key=L.AddLane(side,kind,source)end
     status(ok,key);page.refresh()
     if ok and (source==8 or existing)then E.OpenResourceDetails(bottom and'readout'or'lane',key,true)end
    end)
   end
   if bottom then chooseBar()
   elseif #choices==1 then chooseBar(choices[1].value)
   elseif #choices>1 then E.ResourceChoiceMenu(anchor,choices,nil,chooseBar)end
  end
  local function add(anchor)
   E.ResourceChoiceMenu(anchor,{
    {value='segment',label='Resource bar',glyph='segment',disabled=not panel.absent,hint=panel.absent and'Add health, active power or shield.'or'All resource bars are already in the layout.'},
    {value='bar',label='Timer',glyph='bar',disabled=not panel.room,hint=panel.room and'Track a spell, cast or swing.'or'Five bars are already active on each anchor.'},
    {value='bottom',label='Bottom readout',icon=[[Interface\Icons\Spell_Nature_ManaRegenTotem]],hint='Add an independent duration icon or power ring.'},
   },nil,function(choice)
    if choice=='segment'then addSegment(anchor)else addBar(anchor,choice=='bottom')end
   end)
  end
  panel.addControls={}
  for _,edge in ipairs({'LEFT','RIGHT'})do
   local button=U.Button(panel,'+ Add',46,add);button:SetHeight(24);U.Font(button:GetFontString(),10)
   panel.addControls[edge]=button
   U.Tip(button,'Add a resource bar, timer or independent bottom readout.')
  end
  panel.empty=U.Text(panel,'',56,-65,10,232);panel.empty:SetHeight(42);panel.empty:SetJustifyH('CENTER')


 end
 box.Refresh=function()
  clearPreviewHover(box);stopPreviewMotion(box)
  local previewBefore=box.previewBeforeMove
  box.previewBeforeMove=nil
  for _,panel in pairs(box.panels)do
   wipe(panel.previewCenters);wipe(panel.previewPositions);wipe(panel.previewRows)
  end
  local L=R().TimerLanes;local model=L.GetLayout(true);local cfg=R().GetSettings()
  preparePreview(model.left,L);preparePreview(model.right,L)
  local rowTop=math.max(draw(box.panels.left,model.left.items,model),draw(box.panels.right,model.right.items,model))
  rowTop=rowTop+math.max(bottomPreview(box.panels.left,model.left,rowTop,model),bottomPreview(box.panels.right,model.right,rowTop,model))
  local maxRows=math.max(#model.left.items+#(model.left.readouts or{}),#model.right.items+#(model.right.readouts or{}))
  local panelHeight=math.max(280,rowTop+TOOLS_SPACE+maxRows*ROW_HEIGHT+8)
  local stacked=E.ConfigStacked and E.ConfigStacked()
  box.baseHeight=stacked and(53+2*panelHeight)or(45+panelHeight)
  local docked=details and details.dock==box and details:IsShown()
  if docked then
   E.RefreshResourceDetails()
   details:ClearAllPoints();details:SetPoint('TOPLEFT',box,'TOPLEFT',0,-box.baseHeight-8)
  end
  box:SetHeight(box.baseHeight+(docked and details:GetHeight()+8 or 0))
  for index,side in ipairs({'left','right'})do
   local panel=box.panels[side];local items=model[side].items
   panel:ClearAllPoints();panel:SetPoint('TOPLEFT',box,'TOPLEFT',stacked and 0 or (index-1)*360,-43-(stacked and (index-1)*(panelHeight+8)or 0))
   panel:SetHeight(panelHeight)
   panel.toolsTop,panel.horizontal=rowTop,model.horizontal==true

   panel.title:SetText(model.horizontal and(side=='left'and'Top side'or'Bottom side')or(side=='left'and'Left side'or'Right side'))
   local targets=L.AddTargets and L.AddTargets(side,model)or{};local room=not L.AddTargets
   for _,target in ipairs(targets)do if(target.count or 0)<(target.max or 5)then room=true end end
   local absent=false;for _,kind in ipairs({'health','mana','shield'})do if cfg[kind]and cfg[kind].enabled==false then absent=true end end
   if UnitClass and select(2,UnitClass('player'))=='DRUID'and (cfg.druidManaReadout==false or cfg.mana.textEnabled==false)then absent=true end
   panel.absent,panel.room=absent,room
   for edge,button in pairs(panel.addControls)do
    local x=edge=='LEFT'and 7 or -7
    button:ClearAllPoints();button:SetPoint(edge,panel,'TOP'..edge,x,-ADD_CONTROLS_Y)
   end
   local visibleBar=false
   for _,item in ipairs(items)do if item.previewVisible and not item.controlOnly then visibleBar=true end end
   if visibleBar then panel.empty:Hide()
   else panel.empty:SetText(#items>0 and'Bars are hidden. Enable a row or use + Add.'or'Use + Add to start this side.');panel.empty:Show()end
   for _,entry in ipairs(model[side].readouts or{})do items[#items+1]=entry end
   for i,item in ipairs(items)do
    local row=panel.rows[i]
    if not row then
     row=CreateFrame('Frame',nil,panel);panel.rows[i]=row;row:SetSize(ROW_WIDTH,ROW_HEIGHT)
     row.check=U.Check(row);row.check:SetPoint('TOPLEFT',row,'TOPLEFT',0,-2)
     row.glyph=U.TypeGlyph(row,'bar');row.glyph:SetPoint('TOPLEFT',row,'TOPLEFT',22,-2);row.glyph:EnableMouse(true)
     row.select=CreateFrame('Button',nil,row);row.select:SetPoint('TOPLEFT',row,'TOPLEFT',41,0);row.select:SetSize(165,ROW_HEIGHT)
     row.label=U.Text(row.select,'',2,-3,9,158);row.label:SetHeight(15)
     row.select:SetScript('OnClick',function()
      local item=row.item
      E.OpenResourceDetails(item.kind,item.key,true)
     end)
     local selected=row.select:CreateTexture(nil,'BACKGROUND');selected:SetAllPoints(row.select)
     selected:SetTexture(WHITE);selected:SetVertexColor(.18,.31,.44,.72);selected:Hide();row.selected=selected
     row.before=U.IconButton(row,'Move this bar left','left',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.after=U.IconButton(row,'Move this bar right','right',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.transfer=U.IconButton(row,'Move to the other side','transfer',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.remove=U.IconButton(row,'Remove from layout','remove',nil,ACTION_WIDTH,ROW_HEIGHT)
     row.before:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[1],0)
     row.after:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[2],0)
     row.transfer:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[3],0)
     row.remove:SetPoint('TOPLEFT',row,'TOPLEFT',ACTION_COLUMNS[5],0)
     U.Tip(row.before,'Move this bar left across another bar or its resource segment.');U.Tip(row.after,'Move this bar right across another bar or its resource segment.')
    end
    row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',6,-rowTop-TOOLS_SPACE-(i-1)*ROW_HEIGHT);row.item=item
    local bottom=item.kind=='readout'
    local inPreview=not bottom and item.previewVisible~=false and not item.controlOnly
    row.previewX=panel.previewCenters[item.key]
    if inPreview then panel.previewRows[item.key]=row end
    row.before.actionAvailable=item.kind~='meter'
    row.after.actionAvailable=row.before.actionAvailable
    row.transfer.actionAvailable=true;row.remove.actionAvailable=true
    row.label:SetText((bottom and'Icon · 'or'')..item.label..(item.previewRoute and' · '..item.previewRoute or''));row.check:SetChecked(not not item.enabled)
    local meter=item.kind=='meter';local col=item.enabled and item.color or{.28,.32,.37}
    row.glyph:SetKind(meter and'segment'or'bar',col)
    row.select:SetWidth(meter and 211 or 165)
    row.label:SetWidth(meter and 204 or 158)
    local id=item.kind..':'..item.key
    if details and details:IsShown()and details.context==id then row.selected:Show()else row.selected:Hide()end
    U.Tip(row.select,'Edit '..item.label..'.'..(item.previewHint and '\n'..item.previewHint or''))
    row.transfer:SetScript('OnClick',function(self)
     if bottom then status(L.ChangeReadout(item.key,'transfer'));page.refresh()
     elseif meter then rememberPreviewMove(box);status(R().SwapSides());page.refresh()
     else sendBar(self,item.key,side,page)end
    end)
    U.Tip(row.transfer,meter and'Swap health and power sides. The attached shield follows its resource.'or'Move this bar to an anchor on the other side without swapping or replacing another bar.')
    U.Tip(row.glyph,meter and'Resource segment: shows health, power or shield as pills.'or'Independent bar: shows a timer, swing, combo points or prioritized effects.')
    U.Tip(row.check,meter and E.ConfigTooltip('resources',{key=item.key..'.enabled',label=item.label})or'Enables this bar using its saved priority list. Uncheck to hide it without deleting the list.')
    row.check:SetScript('OnClick',function(self)
     local enabled=not not self:GetChecked()
     local function toggle()
      if bottom then status(L.ChangeReadout(item.key,'toggle'))
      elseif meter then status(L.SetSegmentEnabled(item.key,enabled))else status(L.SetLaneEnabled(item.key,enabled))end
      page.refresh()
     end
     if bottom or enabled then toggle()else fadePreviewItem(box,panel,item,toggle)end
    end)
    row.remove:SetScript('OnClick',function()
     if bottom then status(L.ChangeReadout(item.key,'remove'));page.refresh();return end
     fadePreviewItem(box,panel,item,function()
      if meter then status(L.RemoveSegment(item.key))else status(L.RemoveLane(item.key))end
      if details and details.context==(meter and'meter:'or'lane:')..item.key then details:Hide()end
      page.refresh()
     end)
    end)
    U.Tip(row.remove,meter and'Remove this segment from the layout. Add segment restores its saved appearance.'or'Delete this bar and its priority list. Add bar creates a fresh bar.')
    if bottom then
     U.Tip(row.select,'Edit the bottom readout, timer ring and attachment.')
     U.Tip(row.remove,'Remove this bottom readout and its priority list.')
     U.Tip(row.transfer,'Move this readout to the other side and detach it.')
     for step,b in pairs({[-1]=row.before,[1]=row.after})do
      if items[i+step]and items[i+step].kind=='readout'then b:Enable();b:SetScript('OnClick',function()status(L.ChangeReadout(item.key,step));page.refresh()end)
      else b:Disable()end
     end
    elseif not meter then
     local before,after=false,false
     for n=1,i-1 do if not items[n].controlOnly then before=true end end
     for n=i+1,#items do if items[n].kind~='readout'and not items[n].controlOnly then after=true end end
     if before then row.before:Enable();row.before:SetScript('OnClick',function()rememberPreviewMove(box);status(L.MoveLane(item.key,-1));page.refresh()end)else row.before:Disable()end
     if after then row.after:Enable();row.after:SetScript('OnClick',function()rememberPreviewMove(box);status(L.MoveLane(item.key,1));page.refresh()end)else row.after:Disable()end
    end
    for _,control in ipairs({row.before,row.after,row.transfer,row.remove})do
     if not inPreview and control.actionAvailable then control:Show()else control:Hide()end
    end
    row:Show()
   end
   for i=#items+1,#panel.rows do panel.rows[i]:Hide()end
  end
  if previewBefore then movePreview(box,previewBefore)end
 end
 box.Refresh();return box
end

function E.RefreshResourceEditor()
 if visible(editor)then editor.Refresh()end
 E.RefreshResourceDetails()
end
function E.RefreshResourceTintPreviews()
 local db,lanes,colors
 local function recolor(region)
  if not (region.previewTintKind or region.previewMeter)then return end
  if not colors then
   local resources=R()
   db,lanes=resources.GetSettings(),resources.TimerLanes
   colors={health=resources.ResourceColor('health',db.health),mana=resources.ResourceColor('mana',db.mana),shield=resources.Shield.Color()}
  end
  local color=colors[region.previewTintKind]
  if color then region:SetVertexColor(color[1],color[2],color[3],region.previewTintOpacity)end
  local meter=region.previewMeter
  if meter then
   lanes.UpdatePreviewMeterReadout(meter,db)
   region:SetText(meter.statusText)
   region:SetTextColor(unpack(meter.previewTextColor))
  end
 end
 if visible(editor)then for _,panel in pairs(editor.panels)do eachPreviewRegion(panel,recolor)end end
 for view in pairs(samples)do
  local sample=view.resourceLayoutSample
  if visible(sample)then for _,panel in ipairs(sample.panels)do if visible(panel)then eachPreviewRegion(panel,recolor)end end end
 end
end
end)()
end

-- Generated by export-spell-catalogue.py. IDs only.
-- enUS/patch-enUS-3.MPQ Spell.dbc SHA-256: d5cce1a83550dcfa9eb2f0251dbb11fd24c272534b2b1a9b230924a44d817ab3
-- patch-C.MPQ Spell.dbc SHA-256: 24475b9cccb1a7998925c5d529702221cbb2d528ee4a8d756e746cd3e9816711
-- 62863 unique IDs across 7144 ranges.
EpochModsStormscion.SpellSearchRanges = [[
1 1
3 5
7 7
10 15
17 19
22 22
24 27
31 31
33 35
43 43
45 45
47 47
49 50
53 53
56 56
58 61
65 68
71 72
75 75
77 78
81 81
84 84
87 87
89 89
91 91
96 96
99 101
107 108
110 113
116 116
118 118
120 120
122 122
124 124
126 126
128 128
130 134
136 136
139 139
142 143
145 145
168 168
172 172
184 184
196 205
227 228
246 246
260 266
269 269
271 271
278 279
284 285
324 325
331 332
339 339
348 348
355 355
370 370
379 379
403 403
408 408
421 421
427 428
430 448
453 454
456 459
461 461
463 465
467 472
475 475
482 483
491 491
498 498
512 512
514 514
518 518
522 522
526 530
543 543
546 548
550 550
552 553
555 556
563 563
568 568
578 581
585 589
591 592
594 594
596 598
600 606
633 633
635 635
639 639
642 643
647 647
668 674
676 676
686 689
691 707
709 710
712 712
720 720
724 724
731 731
739 740
742 742
744 747
750 750
755 755
758 759
768 770
772 772
774 774
778 783
785 785
794 794
799 800
802 802
804 804
806 806
812 818
822 831
833 837
845 845
851 851
853 853
857 857
865 865
871 871
879 879
883 883
897 898
905 905
913 913
915 915
921 921
930 930
932 932
939 939
943 943
945 945
952 952
959 959
970 970
974 974
976 976
980 980
982 982
984 984
988 988
990 990
992 992
996 996
1002 1002
1004 1004
1006 1006
1008 1008
1010 1010
1014 1014
1020 1020
1022 1022
1026 1026
1032 1032
1035 1035
1038 1038
1042 1042
1044 1044
1050 1050
1058 1058
1062 1062
1064 1064
1066 1066
1075 1075
1079 1079
1082 1082
1086 1086
1088 1088
1090 1090
1094 1094
1098 1098
1106 1106
1108 1108
1120 1122
1126 1127
1129 1135
1137 1139
1152 1152
1159 1161
1177 1178
1180 1180
1194 1194
1196 1196
1206 1206
1210 1210
1214 1214
1225 1225
1228 1228
1234 1234
1241 1241
1243 1245
1249 1251
1266 1267
1302 1302
1329 1330
1350 1350
1364 1364
1373 1373
1386 1386
1413 1413
1430 1430
1446 1446
1449 1449
1454 1456
1459 1464
1467 1467
1472 1475
1481 1481
1485 1485
1490 1490
1494 1495
1499 1499
1509 1510
1513 1513
1515 1516
1522 1522
1528 1528
1535 1536
1538 1539
1543 1543
1557 1557
1579 1579
1588 1588
1604 1604
1608 1609
1628 1629
1650 1650
1664 1666
1669 1669
1671 1672
1680 1680
1706 1706
1710 1710
1714 1715
1719 1719
1725 1725
1735 1735
1742 1742
1747 1760
1766 1770
1776 1777
1784 1787
1795 1798
1800 1800
1804 1804
1809 1811
1822 1825
1831 1831
1833 1834
1842 1844
1848 1848
1850 1850
1852 1853
1856 1857
1860 1860
1881 1881
1905 1906
1908 1908
1936 1936
1940 1940
1943 1943
1949 1950
1953 1953
1966 1966
1978 1978
1991 1991
2000 2000
2006 2006
2008 2008
2010 2010
2018 2018
2020 2021
2023 2024
2048 2048
2050 2050
2052 2055
2060 2062
2070 2070
2075 2075
2090 2091
2094 2096
2098 2098
2108 2108
2110 2110
2118 2121
2123 2125
2136 2143
2147 2149
2152 2169
2222 2222
2259 2259
2275 2275
2280 2280
2313 2313
2329 2337
2362 2362
2366 2374
2376 2376
2378 2383
2385 2387
2389 2389
2392 2397
2399 2403
2406 2406
2425 2426
2442 2444
2446 2446
2457 2458
2463 2463
2479 2479
2481 2481
2484 2484
2538 2552
2565 2565
2567 2567
2575 2576
2580 2585
2589 2591
2596 2602
2605 2610
2626 2626
2629 2630
2633 2634
2636 2637
2639 2639
2641 2641
2643 2643
2645 2645
2647 2647
2649 2654
2656 2668
2670 2676
2687 2687
2691 2691
2737 2742
2763 2767
2782 2782
2791 2791
2795 2795
2800 2800
2812 2812
2816 2819
2823 2825
2828 2837
2842 2842
2850 2850
2855 2855
2860 2860
2870 2871
2878 2878
2880 2882
2893 2895
2908 2908
2912 2912
2941 2941
2943 2944
2947 2950
2963 2964
2969 2969
2972 2977
2980 2983
2995 2995
3007 3007
3009 3011
3017 3019
3023 3023
3025 3026
3029 3029
3034 3034
3043 3045
3050 3050
3052 3055
3100 3102
3104 3117
3120 3121
3124 3124
3127 3127
3129 3132
3136 3137
3140 3140
3143 3143
3145 3151
3157 3177
3188 3188
3204 3207
3219 3223
3229 3235
3237 3238
3240 3240
3242 3243
3245 3248
3252 3252
3256 3256
3258 3258
3260 3261
3263 3264
3267 3269
3271 3271
3273 3280
3284 3284
3286 3288
3292 3297
3304 3304
3307 3308
3319 3326
3328 3339
3355 3356
3358 3363
3365 3366
3368 3373
3376 3377
3385 3391
3393 3394
3396 3400
3405 3405
3407 3409
3411 3413
3416 3421
3424 3424
3427 3429
3436 3436
3439 3440
3442 3443
3446 3454
3464 3466
3472 3472
3477 3477
3485 3485
3488 3488
3490 3515
3527 3527
3537 3539
3542 3542
3547 3547
3551 3553
3561 3571
3574 3574
3578 3578
3582 3587
3589 3589
3591 3595
3599 3600
3602 3607
3609 3609
3611 3612
3615 3618
3621 3621
3627 3627
3631 3631
3635 3637
3639 3639
3644 3644
3648 3648
3650 3653
3655 3655
3657 3662
3666 3667
3670 3674
3678 3678
3680 3680
3698 3700
3714 3716
3718 3722
3730 3730
3738 3738
3742 3742
3747 3747
3753 3753
3755 3780
3811 3813
3815 3818
3822 3823
3825 3827
3839 3845
3847 3852
3854 3866
3868 3873
3908 3915
3918 3926
3928 3934
3936 3942
3944 3947
3949 3950
3952 3963
3965 3969
3971 3979
4011 4011
4020 4020
4036 4045
4048 4052
4054 4058
4060 4075
4077 4081
4083 4083
4086 4086
4089 4094
4096 4097
4100 4102
4104 4105
4107 4109
4111 4115
4130 4144
4146 4150
4152 4154
4159 4159
4164 4170
4187 4202
4209 4209
4221 4221
4238 4245
4262 4262
4268 4268
4270 4270
4279 4286
4289 4289
4293 4294
4307 4309
4312 4312
4315 4321
4328 4330
4334 4336
4338 4342
4352 4352
4354 4354
4362 4362
4366 4366
4368 4368
4421 4421
4423 4423
4436 4436
4443 4443
4464 4464
4493 4493
4500 4500
4504 4508
4511 4511
4514 4514
4520 4520
4524 4526
4538 4539
4548 4548
4629 4630
4651 4651
4659 4659
4741 4741
4783 4783
4785 4785
4793 4793
4801 4801
4805 4806
4870 4870
4877 4877
4900 4900
4928 4938
4940 4942
4945 4948
4950 4952
4954 4955
4960 4962
4970 4972
4974 4987
4996 5007
5009 5012
5016 5017
5019 5021
5024 5026
5041 5042
5048 5049
5099 5108
5110 5111
5113 5113
5115 5116
5118 5118
5120 5120
5133 5134
5137 5138
5140 5145
5149 5149
5154 5154
5159 5159
5161 5162
5164 5166
5169 5169
5171 5172
5174 5174
5176 5180
5185 5189
5195 5196
5200 5202
5205 5206
5208 5209
5211 5211
5213 5213
5215 5215
5217 5217
5219 5221
5225 5225
5227 5227
5229 5229
5232 5232
5234 5234
5242 5242
5244 5244
5246 5246
5249 5252
5255 5257
5259 5260
5262 5268
5271 5271
5276 5277
5280 5280
5300 5302
5306 5306
5308 5308
5316 5316
5320 5325
5337 5337
5361 5361
5363 5370
5374 5377
5384 5384
5394 5394
5396 5396
5401 5409
5412 5414
5416 5416
5419 5422
5424 5424
5426 5433
5480 5480
5484 5484
5487 5487
5500 5500
5502 5515
5530 5530
5543 5543
5545 5545
5547 5547
5555 5555
5565 5568
5570 5570
5573 5573
5579 5579
5581 5581
5586 5586
5588 5589
5595 5595
5597 5599
5605 5605
5607 5608
5610 5610
5614 5615
5627 5628
5648 5649
5665 5667
5672 5672
5675 5677
5679 5680
5696 5697
5699 5699
5703 5703
5707 5708
5720 5720
5723 5723
5726 5730
5735 5735
5739 5740
5759 5761
5763 5763
5781 5782
5784 5785
5809 5811
5857 5858
5862 5862
5884 5884
5888 5888
5909 5909
5915 5918
5923 5926
5938 5938
5940 5940
5951 5952
5967 5968
5978 5978
5990 5990
6000 6000
6016 6016
6027 6028
6041 6041
6057 6057
6060 6061
6063 6066
6074 6078
6084 6085
6114 6115
6117 6117
6119 6119
6121 6123
6127 6132
6136 6136
6139 6139
6141 6147
6150 6150
6161 6161
6178 6178
6190 6190
6192 6192
6195 6197
6199 6199
6201 6203
6205 6205
6213 6213
6215 6215
6217 6217
6219 6219
6222 6223
6226 6226
6229 6229
6233 6240
6243 6243
6245 6247
6249 6255
6257 6257
6262 6264
6266 6266
6268 6268
6270 6278
6280 6283
6286 6286
6295 6298
6304 6307
6310 6311
6314 6317
6327 6328
6331 6334
6343 6343
6345 6360
6362 6366
6371 6372
6375 6375
6377 6377
6390 6395
6397 6399
6405 6405
6408 6419
6421 6422
6431 6436
6440 6440
6443 6447
6458 6458
6460 6460
6462 6462
6464 6469
6474 6474
6476 6479
6483 6484
6487 6488
6490 6490
6495 6495
6497 6501
6507 6507
6509 6509
6512 6518
6521 6521
6523 6524
6527 6531
6533 6533
6535 6539
6544 6548
6552 6552
6554 6555
6558 6558
6560 6560
6562 6562
6572 6572
6574 6574
6576 6576
6580 6581
6584 6584
6587 6595
6598 6598
6600 6603
6605 6615
6617 6618
6620 6620
6624 6624
6626 6627
6629 6630
6634 6634
6636 6636
6645 6645
6647 6648
6650 6650
6653 6658
6660 6661
6664 6664
6668 6669
6671 6673
6677 6677
6685 6686
6688 6688
6690 6690
6692 6693
6695 6695
6700 6700
6702 6705
6711 6711
6713 6714
6716 6719
6724 6728
6730 6730
6741 6762
6766 6768
6770 6770
6774 6774
6777 6778
6780 6780
6783 6783
6785 6785
6787 6789
6793 6793
6795 6795
6798 6798
6800 6800
6802 6803
6805 6805
6807 6809
6813 6814
6816 6823
6844 6844
6864 6864
6866 6867
6869 6871
6873 6873
6894 6894
6896 6900
6902 6903
6905 6905
6907 6907
6909 6910
6913 6913
6917 6918
6920 6925
6927 6927
6940 6940
6942 6942
6945 6947
6949 6951
6954 6955
6957 6958
6960 6967
6974 6974
6979 6980
6982 6982
6984 6984
6991 6991
6998 6998
7000 7001
7020 7020
7022 7023
7033 7033
7035 7036
7038 7051
7053 7054
7056 7057
7067 7069
7072 7072
7074 7074
7076 7079
7081 7084
7090 7090
7092 7093
7095 7095
7098 7099
7101 7108
7120 7122
7124 7128
7131 7133
7135 7137
7139 7141
7143 7145
7147 7147
7149 7149
7151 7151
7153 7156
7159 7160
7162 7162
7164 7165
7178 7179
7181 7181
7183 7184
7211 7213
7215 7224
7230 7259
7265 7270
7272 7273
7276 7279
7285 7285
7288 7291
7293 7295
7300 7302
7320 7322
7328 7329
7331 7331
7336 7342
7344 7344
7353 7353
7355 7358
7363 7367
7369 7373
7376 7377
7379 7379
7381 7381
7383 7384
7386 7386
7389 7389
7392 7396
7398 7400
7402 7402
7405 7405
7407 7408
7411 7416
7418 7421
7423 7423
7426 7428
7430 7430
7433 7434
7437 7439
7442 7443
7445 7448
7450 7452
7454 7457
7462 7462
7464 7466
7468 7479
7481 7509
7511 7511
7513 7518
7520 7520
7523 7523
7525 7525
7527 7527
7529 7529
7532 7536
7538 7538
7540 7540
7544 7544
7546 7546
7548 7550
7552 7552
7554 7554
7556 7556
7558 7558
7560 7560
7562 7562
7564 7564
7566 7566
7568 7574
7576 7576
7578 7588
7590 7600
7617 7617
7619 7621
7623 7624
7629 7630
7633 7633
7636 7636
7638 7639
7641 7641
7643 7643
7645 7646
7648 7648
7651 7651
7655 7659
7667 7671
7673 7673
7675 7681
7683 7726
7728 7729
7731 7734
7736 7739
7741 7745
7747 7748
7750 7755
7761 7766
7769 7769
7771 7771
7773 7773
7776 7776
7778 7780
7782 7782
7784 7784
7786 7786
7788 7788
7791 7795
7799 7818
7821 7821
7823 7829
7836 7837
7840 7841
7844 7845
7847 7853
7855 7855
7857 7857
7859 7859
7861 7861
7863 7863
7865 7865
7867 7867
7870 7870
7874 7885
7887 7887
7891 7893
7896 7897
7901 7916
7920 7920
7922 7929
7932 7935
7938 7955
7960 7962
7964 7979
7992 7994
7997 8001
8004 8005
8008 8008
8010 8010
8012 8012
8014 8014
8016 8019
8024 8024
8026 8030
8033 8034
8037 8038
8040 8042
8044 8046
8050 8050
8052 8053
8056 8056
8058 8058
8063 8068
8070 8073
8075 8076
8078 8078
8082 8085
8087 8092
8094 8106
8112 8122
8124 8124
8129 8129
8131 8131
8134 8134
8136 8143
8145 8157
8160 8163
8166 8168
8170 8172
8176 8179
8181 8182
8184 8185
8187 8188
8190 8192
8195 8195
8198 8198
8202 8205
8208 8213
8215 8215
8217 8227
8229 8230
8232 8232
8235 8235
8238 8238
8240 8240
8242 8243
8245 8251
8253 8253
8255 8260
8262 8279
8281 8283
8285 8286
8288 8289
8292 8293
8295 8295
8299 8299
8312 8322
8324 8324
8326 8329
8331 8334
8338 8339
8342 8342
8344 8349
8352 8355
8357 8368
8372 8380
8382 8388
8391 8402
8406 8408
8412 8419
8422 8423
8425 8428
8433 8435
8437 8453
8455 8465
8467 8467
8483 8483
8489 8489
8492 8499
8502 8505
8510 8512
8514 8517
8532 8532
8552 8555
8593 8596
8598 8604
8606 8607
8609 8609
8611 8613
8615 8621
8623 8624
8627 8627
8629 8629
8631 8633
8637 8637
8639 8640
8643 8643
8645 8647
8649 8650
8654 8656
8672 8677
8679 8682
8685 8694
8696 8696
8699 8699
8712 8716
8721 8722
8724 8725
8732 8737
8747 8747
8758 8758
8760 8760
8762 8762
8764 8764
8766 8766
8768 8768
8770 8770
8772 8772
8774 8774
8776 8776
8778 8778
8780 8780
8782 8782
8784 8784
8786 8786
8788 8789
8791 8791
8793 8793
8795 8795
8797 8797
8799 8800
8802 8802
8804 8804
8806 8806
8809 8809
8812 8814
8816 8818
8820 8820
8822 8822
8832 8836
8852 8858
8872 8876
8878 8878
8880 8880
8892 8895
8897 8903
8905 8905
8907 8907
8909 8910
8912 8914
8916 8919
8921 8921
8924 8929
8936 8936
8938 8941
8946 8947
8949 8951
8955 8955
8972 8972
8980 8981
8983 8983
8985 8986
8988 8990
8992 8992
8994 8998
9000 9000
9002 9005
9007 9010
9012 9012
9032 9036
9052 9053
9055 9060
9062 9062
9064 9065
9068 9068
9070 9070
9072 9072
9074 9074
9077 9082
9084 9084
9092 9093
9095 9125
9127 9128
9132 9149
9156 9157
9159 9160
9163 9163
9172 9179
9192 9202
9204 9208
9220 9224
9232 9235
9252 9253
9256 9269
9271 9271
9273 9273
9275 9276
9294 9298
9304 9308
9314 9318
9324 9336
9342 9347
9357 9361
9372 9373
9392 9417
9433 9433
9435 9439
9452 9464
9472 9474
9478 9478
9481 9485
9487 9490
9492 9493
9512 9513
9515 9515
9532 9532
9552 9552
9572 9579
9582 9584
9586 9587
9590 9592
9594 9595
9612 9617
9632 9636
9653 9654
9657 9658
9672 9672
9712 9712
9733 9741
9743 9745
9747 9747
9749 9750
9752 9752
9754 9754
9756 9756
9758 9758
9760 9779
9781 9791
9795 9796
9798 9800
9806 9806
9810 9811
9813 9814
9818 9818
9820 9821
9823 9824
9826 9827
9829 9830
9833 9835
9839 9841
9845 9846
9849 9850
9852 9853
9856 9858
9862 9863
9866 9867
9874 9876
9879 9881
9884 9885
9888 9889
9892 9892
9894 9894
9896 9896
9898 9898
9900 9901
9903 9904
9906 9908
9910 9910
9912 9913
9915 9916
9918 9918
9920 9921
9926 9926
9928 9928
9930 9931
9933 9933
9935 9935
9937 9937
9939 9939
9941 9943
9945 9945
9949 9950
9952 9952
9954 9954
9956 9957
9959 9959
9961 9961
9964 9964
9966 9966
9968 9968
9970 9970
9972 9972
9974 9974
9976 9977
9979 9980
9983 9983
9985 9987
9991 9993
9995 9995
9997 10001
10003 10003
10005 10005
10007 10007
10009 10009
10011 10011
10013 10013
10015 10015
10017 10018
10021 10022
10032 10032
10052 10061
10072 10074
10092 10098
10101 10101
10113 10113
10132 10132
10134 10134
10136 10151
10156 10166
10169 10181
10185 10212
10215 10227
10230 10231
10239 10239
10244 10260
10263 10268
10270 10270
10273 10274
10277 10278
10290 10293
10298 10301
10308 10308
10310 10310
10312 10314
10318 10318
10321 10322
10324 10324
10326 10326
10328 10329
10340 10342
10344 10348
10351 10351
10368 10371
10373 10373
10387 10392
10395 10396
10399 10400
10403 10408
10412 10414
10418 10418
10423 10428
10431 10432
10435 10438
10441 10442
10444 10445
10447 10448
10451 10452
10454 10456
10458 10463
10466 10468
10472 10473
10476 10479
10482 10482
10486 10487
10490 10491
10493 10497
10499 10499
10507 10507
10509 10509
10511 10511
10516 10516
10518 10518
10520 10521
10523 10526
10529 10529
10531 10531
10533 10535
10537 10538
10542 10542
10544 10544
10546 10546
10548 10548
10550 10550
10552 10552
10554 10554
10556 10556
10558 10558
10560 10560
10562 10562
10564 10564
10566 10566
10568 10568
10570 10570
10572 10572
10574 10574
10576 10587
10595 10596
10598 10601
10604 10605
10607 10614
10617 10619
10621 10623
10626 10627
10630 10630
10632 10632
10647 10647
10650 10651
10653 10654
10656 10663
10665 10723
10727 10727
10729 10734
10737 10738
10747 10747
10767 10772
10787 10790
10792 10805
10807 10807
10828 10841
10843 10843
10846 10861
10863 10870
10872 10876
10880 10881
10887 10888
10890 10890
10892 10894
10898 10901
10906 10909
10911 10912
10915 10917
10921 10921
10927 10929
10933 10934
10937 10938
10941 10942
10945 10947
10951 10953
10955 10955
10957 10958
10960 10961
10963 10969
10987 10987
11007 11021
11023 11024
11027 11027
11048 11048
11067 11071
11078 11078
11080 11080
11082 11089
11094 11095
11100 11100
11103 11103
11108 11108
11113 11113
11115 11115
11119 11120
11124 11124
11129 11132
11147 11147
11151 11151
11160 11160
11165 11165
11170 11170
11175 11175
11180 11180
11185 11185
11189 11190
11195 11198
11201 11207
11209 11210
11213 11213
11222 11222
11232 11232
11237 11237
11242 11242
11247 11247
11252 11252
11255 11255
11264 11264
11267 11269
11273 11275
11279 11281
11285 11286
11289 11290
11293 11294
11297 11297
11299 11300
11303 11303
11305 11307
11310 11311
11314 11315
11319 11319
11327 11343
11348 11359
11362 11368
11371 11371
11374 11374
11387 11387
11389 11400
11402 11407
11409 11410
11412 11420
11426 11426
11428 11428
11430 11431
11433 11438
11440 11446
11448 11454
11456 11481
11485 11485
11487 11487
11504 11504
11511 11513
11515 11515
11518 11528
11534 11535
11537 11545
11547 11551
11554 11556
11560 11560
11564 11568
11572 11574
11578 11578
11580 11581
11584 11585
11591 11593
11595 11597
11600 11601
11604 11605
11608 11612
11629 11629
11632 11643
11645 11645
11647 11647
11649 11650
11654 11654
11657 11661
11665 11665
11667 11668
11671 11672
11675 11675
11677 11678
11681 11684
11687 11689
11693 11695
11699 11700
11703 11704
11707 11708
11711 11713
11717 11717
11719 11719
11721 11722
11725 11726
11729 11730
11732 11735
11739 11740
11755 11763
11766 11767
11770 11787
11789 11792
11794 11804
11815 11826
11828 11831
11835 11841
11855 11855
11876 11879
11884 11895
11898 11904
11918 11923
11939 11939
11958 11964
11966 11966
11968 11972
11974 11978
11980 11981
11983 11986
11988 11990
11992 11994
11998 11998
12001 12002
12018 12024
12038 12040
12042 12099
12118 12118
12127 12128
12130 12131
12134 12134
12139 12139
12151 12151
12158 12163
12166 12170
12174 12181
12187 12189
12198 12199
12218 12218
12241 12246
12248 12248
12250 12260
12278 12290
12292 12292
12294 12304
12308 12308
12310 12313
12317 12325
12327 12330
12332 12332
12338 12342
12345 12351
12353 12355
12357 12360
12378 12380
12398 12400
12418 12421
12438 12438
12458 12461
12463 12464
12466 12473
12475 12475
12479 12480
12483 12497
12500 12512
12518 12526
12528 12531
12533 12546
12548 12557
12560 12562
12564 12565
12569 12569
12571 12571
12574 12579
12584 12587
12589 12592
12594 12603
12605 12609
12611 12627
12639 12639
12642 12642
12654 12660
12663 12668
12670 12672
12674 12678
12681 12682
12684 12686
12689 12690
12693 12697
12699 12705
12707 12707
12709 12728
12731 12755
12758 12766
12768 12768
12774 12774
12781 12785
12787 12790
12795 12800
12802 12816
12818 12818
12821 12826
12834 12858
12860 12868
12872 12873
12876 12891
12895 12900
12902 12908
12938 12939
12941 12943
12945 12950
12952 12953
12956 12956
12958 12964
12966 12976
12980 12985
12998 13010
13013 13013
13018 13022
13028 13033
13043 13049
13099 13099
13119 13120
13138 13143
13158 13159
13161 13161
13163 13163
13165 13168
13180 13181
13183 13184
13198 13198
13218 13220
13222 13230
13234 13241
13258 13262
13278 13281
13298 13299
13318 13323
13325 13327
13338 13342
13358 13358
13360 13366
13368 13372
13374 13378
13380 13390
13398 13399
13418 13419
13421 13421
13424 13424
13438 13446
13459 13459
13461 13464
13466 13466
13478 13482
13484 13494
13496 13498
13500 13501
13503 13503
13518 13520
13522 13524
13526 13530
13532 13534
13536 13536
13538 13538
13540 13544
13548 13555
13563 13567
13578 13579
13582 13587
13589 13599
13601 13608
13611 13612
13614 13617
13619 13620
13622 13622
13624 13626
13628 13628
13630 13633
13635 13635
13637 13637
13639 13640
13642 13642
13644 13644
13646 13646
13648 13648
13650 13653
13655 13655
13657 13657
13659 13659
13661 13661
13663 13665
13667 13678
13687 13687
13689 13690
13692 13693
13695 13695
13697 13698
13700 13700
13702 13702
13704 13707
13709 13709
13712 13716
13727 13730
13732 13733
13735 13748
13750 13750
13752 13752
13754 13754
13767 13767
13787 13797
13800 13810
13812 13813
13815 13815
13817 13817
13819 13828
13830 13832
13835 13836
13838 13841
13843 13849
13851 13858
13860 13860
13862 13868
13872 13872
13874 13875
13877 13882
13884 13884
13886 13887
13889 13890
13895 13903
13905 13905
13907 13910
13912 13915
13917 13918
13920 13923
13927 13928
13930 13931
13933 13933
13935 13935
13937 13937
13939 13939
13941 13941
13943 13943
13945 13945
13947 13948
13951 13954
13958 13973
13975 13983
14008 14008
14027 14027
14030 14030
14032 14034
14047 14057
14062 14066
14070 14076
14079 14083
14087 14087
14089 14089
14093 14094
14097 14100
14102 14106
14108 14122
14124 14130
14132 14149
14156 14181
14183 14183
14185 14186
14189 14190
14193 14195
14198 14206
14208 14210
14227 14227
14247 14254
14260 14274
14278 14295
14297 14305
14307 14311
14313 14327
14329 14331
14369 14369
14371 14371
14379 14380
14383 14430
14433 14433
14435 14444
14447 14512
14514 14518
14520 14528
14530 14535
14537 14744
14747 14752
14767 14772
14774 14777
14780 14799
14801 14803
14806 14807
14809 14810
14813 14814
14816 14819
14821 14829
14847 14847
14867 14875
14887 14895
14897 14898
14900 14904
14907 14930
14932 14932
14934 14995
15007 15014
15017 15018
15020 15020
15024 15031
15033 15033
15036 15044
15047 15068
15087 15097
15107 15112
15114 15114
15117 15120
15122 15128
15167 15167
15187 15187
15207 15208
15211 15211
15227 15239
15241 15245
15247 15250
15252 15255
15257 15286
15288 15288
15290 15290
15292 15296
15303 15314
15316 15318
15320 15320
15323 15338
15340 15347
15349 15349
15354 15357
15359 15359
15362 15363
15366 15367
15388 15394
15396 15408
15427 15431
15437 15442
15444 15451
15453 15453
15456 15456
15458 15458
15461 15468
15470 15475
15487 15491
15493 15508
15529 15539
15547 15550
15567 15578
15580 15583
15585 15596
15598 15605
15607 15612
15614 15621
15627 15633
15636 15636
15641 15643
15646 15662
15664 15668
15687 15696
15698 15702
15708 15717
15727 15730
15732 15737
15739 15746
15748 15750
15752 15753
15758 15795
15797 15802
15804 15833
15847 15853
15855 15856
15859 15861
15863 15863
15865 15865
15867 15867
15869 15907
15909 15910
15912 15917
15919 15931
15933 15933
15935 15935
15937 15958
15967 15973
15976 15976
15978 15982
15993 15993
15998 16007
16027 16029
16031 16035
16037 16041
16043 16060
16067 16084
16086 16086
16089 16089
16092 16122
16128 16128
16130 16130
16134 16136
16138 16147
16153 16153
16160 16161
16164 16164
16166 16173
16176 16182
16184 16184
16186 16191
16194 16198
16205 16237
16240 16240
16243 16250
16252 16259
16261 16262
16266 16266
16268 16268
16271 16274
16277 16284
16287 16287
16290 16291
16293 16293
16295 16295
16298 16316
16319 16319
16321 16329
16331 16337
16339 16346
16349 16356
16359 16359
16362 16362
16364 16373
16375 16375
16378 16381
16387 16393
16396 16396
16400 16416
16418 16421
16423 16424
16426 16433
16447 16470
16472 16474
16487 16499
16502 16502
16507 16511
16513 16515
16527 16534
16536 16542
16544 16544
16548 16570
16572 16583
16587 16604
16606 16606
16608 16615
16617 16624
16627 16631
16633 16667
16689 16689
16697 16698
16707 16732
16734 16746
16756 16758
16763 16763
16765 16772
16775 16796
16798 16801
16803 16807
16809 16822
16827 16836
16838 16840
16843 16847
16850 16850
16856 16862
16864 16878
16880 16886
16888 16901
16908 16914
16916 16916
16918 16924
16927 16931
16934 16944
16947 16949
16952 16954
16958 16961
16965 16975
16978 16980
16982 16999
17002 17016
17038 17045
17047 17048
17050 17061
17063 17078
17080 17081
17085 17095
17097 17097
17099 17099
17104 17108
17111 17124
17131 17134
17136 17181
17183 17183
17186 17187
17189 17191
17194 17281
17283 17294
17307 17308
17310 17315
17319 17324
17327 17334
17347 17348
17350 17353
17364 17364
17366 17372
17390 17393
17398 17402
17405 17405
17407 17408
17427 17432
17434 17435
17439 17439
17441 17443
17445 17490
17492 17496
17498 17501
17503 17513
17527 17531
17533 17540
17543 17557
17559 17567
17570 17580
17607 17611
17613 17613
17615 17639
17646 17653
17667 17684
17686 17692
17694 17695
17697 17698
17707 17709
17712 17713
17715 17716
17727 17731
17734 17755
17767 17794
17796 17805
17809 17816
17818 17857
17859 17860
17863 17863
17866 17887
17889 17930
17933 17935
17939 17939
17941 17941
17943 17963
17987 18050
18052 18058
18060 18064
18066 18101
18103 18116
18118 18142
18144 18147
18149 18153
18159 18159
18163 18167
18172 18180
18182 18214
18217 18220
18222 18223
18229 18234
18238 18249
18260 18262
18264 18278
18280 18282
18288 18289
18307 18309
18327 18328
18347 18364
18367 18369
18371 18392
18395 18425
18427 18464
18469 18469
18476 18476
18498 18503
18530 18531
18533 18535
18540 18555
18557 18557
18559 18562
18564 18576
18578 18634
18647 18647
18649 18658
18661 18663
18666 18666
18669 18711
18727 18731
18733 18733
18735 18744
18747 18750
18754 18756
18759 18759
18761 18765
18767 18773
18787 18805
18807 18807
18809 18822
18826 18829
18831 18833
18847 18848
18867 18871
18873 18874
18879 18881
18887 18887
18907 18908
18930 18932
18936 18938
18941 18960
18967 18980
18983 18997
19007 19007
19027 19033
19047 19055
19057 19109
19127 19138
19150 19153
19155 19155
19159 19160
19168 19168
19179 19181
19184 19185
19194 19196
19199 19199
19213 19213
19223 19223
19226 19233
19236 19245
19249 19287
19290 19290
19294 19312
19319 19319
19362 19373
19376 19377
19380 19388
19391 19397
19407 19431
19433 19474
19476 19476
19478 19494
19496 19503
19505 19516
19527 19527
19548 19561
19564 19567
19569 19575
19577 19610
19612 19612
19614 19669
19674 19717
19719 19723
19725 19740
19742 19742
19746 19746
19749 19750
19752 19753
19755 19755
19767 19781
19784 19788
19790 19802
19804 19806
19808 19838
19850 19850
19852 19854
19869 19874
19876 19876
19878 19891
19895 19903
19927 19927
19931 19932
19937 19943
19951 19953
19970 19975
19977 19979
19983 19992
20000 20043
20045 20064
20066 20066
20091 20092
20096 20105
20111 20121
20127 20128
20130 20150
20153 20154
20162 20162
20164 20168
20170 20175
20177 20182
20184 20190
20192 20201
20203 20203
20205 20226
20228 20230
20233 20240
20243 20245
20249 20277
20279 20303
20305 20308
20310 20324
20326 20327
20329 20337
20340 20361
20364 20364
20367 20410
20420 20420
20424 20436
20449 20449
20463 20470
20473 20484
20487 20489
20492 20496
20500 20514
20527 20553
20555 20560
20563 20570
20572 20579
20582 20587
20589 20600
20602 20610
20614 20620
20623 20627
20629 20631
20647 20650
20654 20658
20660 20669
20672 20672
20676 20688
20690 20702
20705 20720
20723 20723
20725 20726
20729 20729
20731 20737
20739 20743
20746 20748
20751 20765
20770 20770
20772 20773
20776 20777
20782 20795
20797 20798
20800 20802
20804 20832
20847 20849
20853 20855
20858 20858
20861 20864
20869 20869
20872 20877
20882 20891
20893 20893
20895 20895
20897 20897
20900 20906
20909 20916
20918 20920
20922 20925
20927 20930
20936 20937
20939 20939
20959 20959
20961 20969
20987 20989
21007 21014
21027 21027
21029 21030
21047 21064
21066 21082
21084 21084
21086 21100
21107 21118
21127 21144
21147 21147
21149 21165
21167 21175
21178 21181
21183 21190
21207 21207
21227 21230
21247 21249
21267 21268
21287 21288
21307 21307
21327 21327
21330 21343
21345 21372
21387 21402
21407 21539
21541 21549
21551 21554
21556 21556
21559 21559
21561 21566
21587 21590
21592 21655
21667 21670
21687 21688
21707 21709
21727 21735
21737 21737
21740 21741
21744 21745
21747 21749
21751 21751
21767 21767
21787 21791
21793 21795
21807 21809
21827 21838
21840 21841
21847 21850
21853 21853
21855 21874
21878 21887
21889 21914
21916 21917
21919 21923
21925 21932
21934 21940
21942 21943
21945 21945
21949 21973
21975 21980
21987 21992
22007 22012
22027 22027
22047 22054
22067 22068
22088 22106
22108 22121
22127 22128
22147 22147
22167 22168
22187 22203
22205 22211
22227 22227
22247 22247
22267 22291
22311 22313
22331 22331
22334 22336
22351 22357
22371 22373
22391 22393
22411 22429
22431 22431
22433 22433
22436 22436
22438 22442
22458 22460
22478 22480
22482 22483
22498 22498
22518 22520
22538 22539
22558 22568
22570 22570
22572 22582
22586 22600
22618 22620
22638 22697
22699 22701
22703 22704
22707 22707
22709 22711
22713 22725
22727 22727
22729 22732
22734 22739
22741 22752
22755 22757
22759 22759
22761 22761
22764 22767
22778 22790
22792 22793
22795 22795
22797 22797
22799 22808
22810 22818
22820 22823
22825 22825
22827 22829
22833 22833
22835 22838
22840 22850
22852 22852
22854 22860
22863 22870
22876 22888
22890 22891
22893 22893
22895 22896
22899 22902
22904 22917
22919 22928
22935 22951
22958 22959
22965 22972
22975 23006
23008 23025
23028 23028
23030 23044
23046 23082
23096 23097
23099 23099
23101 23110
23113 23129
23131 23161
23168 23177
23179 23190
23192 23196
23199 23210
23212 23215
23217 23233
23235 23258
23260 23262
23264 23269
23271 23279
23298 23304
23307 23357
23359 23365
23378 23394
23396 23399
23401 23402
23405 23420
23422 23436
23439 23462
23464 23464
23466 23493
23498 23507
23509 23516
23518 23519
23523 23542
23544 23578
23580 23595
23598 23598
23600 23605
23618 23623
23625 23629
23632 23633
23636 23639
23642 23642
23644 23646
23648 23650
23652 23653
23658 23667
23674 23710
23719 23738
23758 23777
23779 23787
23789 23790
23792 23804
23811 23811
23822 23845
23848 23853
23858 23867
23878 23878
23880 23881
23885 23897
23918 23925
23929 23954
23958 23975
23978 23979
23989 23992
23998 24024
24038 24093
24097 24097
24099 24099
24101 24112
24117 24117
24121 24125
24131 24141
24148 24151
24153 24165
24167 24169
24171 24173
24178 24199
24201 24215
24217 24219
24221 24226
24228 24233
24235 24259
24261 24268
24274 24275
24279 24285
24288 24297
24300 24304
24306 24328
24331 24337
24339 24357
24360 24368
24374 24379
24382 24384
24388 24399
24401 24402
24405 24418
24420 24441
24443 24467
24469 24469
24471 24471
24474 24480
24482 24483
24486 24495
24497 24500
24502 24516
24529 24532
24542 24547
24549 24562
24571 24571
24573 24598
24600 24605
24610 24612
24614 24632
24635 24635
24637 24655
24658 24659
24661 24662
24664 24664
24666 24694
24696 24703
24705 24737
24740 24748
24750 24763
24765 24782
24784 24793
24795 24796
24799 24807
24809 24811
24813 24829
24831 24854
24857 24858
24863 24875
24883 24907
24910 24910
24912 24914
24918 24921
24923 24940
24942 24977
24982 24995
24997 25037
25039 25044
25046 25046
25048 25060
25063 25074
25076 25086
25098 25102
25104 25130
25139 25140
25142 25143
25145 25146
25148 25153
25155 25155
25157 25172
25174 25195
25198 25203
25207 25208
25210 25213
25217 25218
25221 25222
25225 25225
25228 25231
25233 25236
25241 25242
25245 25248
25251 25253
25255 25255
25258 25258
25260 25260
25262 25264
25266 25266
25269 25269
25272 25275
25278 25278
25280 25292
25294 25302
25304 25309
25311 25312
25314 25318
25320 25323
25329 25329
25331 25331
25339 25339
25345 25347
25349 25349
25351 25351
25357 25357
25359 25364
25367 25368
25371 25375
25378 25380
25383 25384
25387 25387
25389 25389
25391 25392
25396 25396
25410 25410
25420 25420
25422 25425
25429 25431
25433 25433
25435 25435
25437 25437
25439 25442
25446 25446
25448 25449
25454 25454
25457 25457
25461 25462
25464 25465
25467 25467
25469 25473
25477 25477
25479 25479
25485 25485
25488 25490
25493 25493
25495 25495
25497 25498
25500 25501
25503 25509
25512 25516
25525 25525
25527 25528
25530 25531
25533 25533
25535 25535
25537 25539
25546 25547
25550 25552
25555 25555
25557 25557
25559 25560
25562 25563
25565 25567
25569 25570
25572 25574
25577 25577
25585 25587
25590 25590
25592 25592
25595 25596
25599 25600
25602 25608
25610 25610
25612 25615
25617 25622
25640 25641
25645 25646
25648 25657
25659 25661
25667 25669
25671 25673
25675 25704
25706 25706
25708 25713
25715 25722
25724 25750
25752 25775
25777 25836
25838 25856
25858 25861
25863 25909
25911 25914
25916 25916
25918 25918
25921 25938
25941 25941
25944 25945
25947 25947
25952 25954
25956 25957
25975 25975
25988 26023
26025 26025
26027 26027
26029 26030
26034 26036
26038 26038
26041 26087
26090 26090
26092 26119
26121 26123
26125 26137
26139 26218
26220 26222
26224 26237
26239 26265
26268 26268
26270 26277
26279 26279
26281 26287
26290 26295
26297 26329
26331 26342
26344 26377
26379 26379
26381 26385
26388 26410
26412 26412
26414 26428
26442 26443
26446 26448
26450 26465
26467 26467
26469 26481
26483 26525
26527 26529
26532 26533
26536 26536
26538 26544
26546 26573
26575 26582
26584 26594
26596 26610
26612 26619
26622 26628
26630 26634
26636 26639
26641 26644
26646 26649
26651 26651
26654 26656
26658 26666
26668 26688
26690 26690
26692 26737
26740 26787
26789 26793
26796 26802
26814 26814
26837 26839
26846 26846
26861 26870
26872 26876
26878 26892
26896 26912
26914 26916
26918 26918
26920 26921
26923 26928
26967 26969
26972 27016
27018 27033
27037 27039
27042 27051
27053 27060
27063 27063
27065 27076
27078 27080
27082 27082
27085 27090
27093 27097
27099 27099
27101 27105
27107 27128
27130 27155
27158 27160
27162 27162
27165 27166
27168 27171
27173 27180
27183 27184
27186 27206
27208 27226
27228 27228
27230 27230
27235 27250
27254 27255
27258 27261
27263 27277
27280 27283
27285 27291
27338 27338
27344 27344
27346 27354
27360 27362
27364 27364
27366 27366
27375 27376
27378 27387
27389 27398
27418 27420
27433 27433
27441 27441
27448 27448
27486 27500
27503 27507
27509 27527
27529 27530
27532 27573
27575 27590
27597 27611
27613 27624
27626 27641
27643 27646
27648 27648
27650 27678
27680 27681
27683 27683
27685 27704
27706 27706
27708 27725
27731 27731
27733 27733
27737 27749
27752 27756
27758 27760
27762 27766
27768 27771
27773 27795
27797 27808
27810 27820
27824 27832
27836 27837
27839 27841
27846 27853
27855 27855
27859 27871
27873 27874
27879 28035
28041 28041
28054 28054
28056 28056
28059 28059
28062 28062
28078 28078
28081 28118
28125 28127
28129 28129
28131 28149
28151 28169
28172 28172
28175 28177
28179 28179
28182 28190
28194 28201
28203 28210
28216 28227
28234 28244
28247 28247
28250 28267
28269 28269
28271 28276
28278 28278
28280 28283
28285 28285
28287 28294
28297 28303
28305 28316
28318 28327
28329 28330
28332 28355
28358 28362
28364 28367
28369 28371
28373 28375
28377 28386
28388 28389
28391 28397
28401 28402
28404 28410
28412 28429
28431 28434
28438 28463
28467 28474
28478 28482
28486 28509
28511 28524
28526 28610
28612 28612
28614 28622
28624 28625
28627 28630
28663 28669
28672 28758
28760 28836
28838 28866
28868 28878
28880 28887
28890 28910
28912 28921
28923 28959
28961 28961
28969 28969
28987 29042
29044 29047
29049 29052
29054 29055
29058 29077
29079 29080
29082 29082
29084 29084
29086 29099
29101 29122
29124 29160
29162 29162
29164 29164
29166 29166
29168 29168
29170 29173
29175 29185
29187 29206
29208 29214
29216 29218
29220 29221
29223 29228
29230 29252
29255 29258
29261 29263
29265 29288
29290 29300
29302 29330
29332 29341
29343 29345
29348 29348
29350 29351
29354 29364
29369 29369
29371 29372
29376 29423
29425 29448
29451 29463
29467 29526
29528 29528
29530 29553
29555 29595
29598 29630
29632 29677
29679 29686
29688 29688
29690 29705
29707 29708
29710 29729
29731 29731
29759 29770
29773 29773
29776 29776
29785 29785
29787 29788
29790 29790
29792 29794
29799 29802
29805 29807
29809 29809
29815 29815
29820 29820
29825 29834
29836 29838
29840 29842
29844 29852
29856 29859
29863 29876
29878 29886
29888 29889
29893 29901
29903 29911
29915 29928
29930 29943
29945 29973
29975 29979
29981 29986
29988 29998
30000 30000
30002 30020
30022 30025
30028 30033
30035 30037
30039 30039
30042 30044
30049 30066
30069 30070
30074 30083
30087 30123
30126 30141
30143 30156
30160 30161
30164 30168
30170 30171
30173 30232
30234 30321
30324 30344
30346 30354
30356 30358
30382 30383
30395 30398
30400 30408
30410 30449
30451 30482
30485 30487
30489 30576
30584 30584
30598 30621
30623 30625
30627 30639
30641 30643
30645 30648
30651 30662
30664 30691
30693 30708
30717 30717
30719 30719
30726 30726
30731 30745
30747 30749
30751 30758
30761 30775
30777 30781
30785 30819
30822 30860
30864 30869
30872 30895
30897 30920
30923 30946
30948 30964
30966 30994
30997 31003
31008 31016
31018 31018
31022 31026
31030 31033
31035 31043
31045 31073
31075 31092
31094 31118
31120 31126
31130 31131
31138 31139
31149 31149
31206 31213
31216 31231
31233 31242
31244 31245
31247 31275
31277 31277
31279 31296
31298 31299
31302 31306
31308 31342
31344 31348
31350 31465
31467 31467
31469 31470
31472 31483
31485 31486
31497 31497
31513 31520
31522 31522
31524 31535
31537 31541
31543 31558
31560 31560
31562 31567
31569 31575
31579 31589
31591 31596
31598 31602
31604 31643
31651 31651
31656 31680
31682 31694
31696 31709
31713 31713
31715 31743
31745 31768
31770 31777
31779 31779
31781 31782
31784 31786
31788 31790
31792 31794
31796 31804
31806 31808
31810 31819
31821 31830
31833 31854
31858 31873
31876 31889
31892 31893
31895 31896
31898 31907
31909 31924
31926 31930
31932 31946
31948 31952
31954 31966
31968 31986
31988 32031
32036 32082
32086 32087
32092 32096
32098 32098
32101 32106
32108 32114
32116 32118
32120 32140
32142 32143
32145 32165
32167 32176
32178 32179
32182 32182
32184 32188
32190 32200
32202 32205
32210 32211
32213 32216
32218 32229
32231 32231
32233 32255
32257 32261
32264 32268
32270 32272
32274 32274
32278 32286
32289 32292
32295 32309
32311 32343
32345 32349
32352 32353
32355 32373
32375 32376
32378 32379
32381 32412
32414 32433
32437 32441
32444 32485
32487 32504
32546 32546
32548 32551
32553 32580
32582 32595
32599 32607
32609 32643
32645 32649
32651 32652
32654 32657
32659 32659
32662 32668
32673 32679
32682 32684
32686 32687
32689 32701
32703 32703
32705 32712
32714 32714
32716 32752
32754 32754
32756 32756
32759 32760
32762 32766
32769 32774
32776 32814
32816 32820
32826 32832
32834 32835
32837 32842
32844 32846
32848 32874
32885 32922
32924 32946
32948 32971
32973 32974
32976 32982
32984 32985
32988 32996
32999 32999
33002 33045
33047 33051
33053 33057
33059 33064
33066 33074
33076 33083
33085 33091
33093 33154
33158 33209
33213 33215
33221 33225
33227 33230
33232 33242
33244 33247
33250 33250
33253 33297
33299 33299
33316 33320
33322 33357
33359 33367
33370 33377
33381 33395
33397 33405
33408 33460
33462 33480
33482 33491
33493 33502
33504 33529
33531 33572
33581 33587
33589 33592
33595 33597
33599 33607
33609 33645
33648 33655
33657 33657
33659 33671
33673 33673
33675 33691
33693 33693
33695 33713
33715 33717
33719 33723
33725 33726
33728 33738
33740 33746
33750 33750
33754 33761
33763 33763
33765 33770
33772 33776
33778 33790
33792 33856
33859 33862
33865 33869
33871 33873
33876 33883
33886 33901
33903 33919
33921 33933
33936 33938
33943 33944
33946 33978
33980 33997
33999 34029
34034 34036
34038 34040
34061 34065
34067 34069
34071 34076
34079 34084
34086 34100
34102 34103
34105 34116
34118 34145
34147 34156
34158 34177
34181 34206
34209 34244
34246 34247
34249 34263
34265 34300
34302 34381
34383 34384
34386 34419
34423 34439
34441 34457
34459 34503
34506 34511
34513 34522
34524 34530
34532 34551
34557 34557
34569 34578
34580 34590
34592 34593
34597 34598
34600 34600
34602 34603
34605 34608
34611 34630
34632 34632
34634 34635
34637 34637
34639 34646
34648 34648
34650 34668
34670 34670
34672 34675
34679 34679
34681 34712
34714 34722
34725 34737
34739 34743
34745 34815
34817 34830
34832 34854
34856 34861
34863 34866
34871 34881
34883 34889
34891 34917
34919 34920
34922 34922
34924 34925
34928 34961
34966 34966
34968 34971
34973 34984
34989 34994
34996 34999
35004 35020
35022 35023
35025 35025
35027 35037
35039 35041
35046 35047
35049 35081
35083 35084
35086 35089
35091 35092
35094 35148
35150 35163
35165 35166
35168 35210
35229 35231
35234 35247
35249 35268
35270 35278
35280 35314
35316 35323
35325 35344
35346 35364
35366 35399
35401 35443
35445 35460
35463 35496
35498 35511
35513 35565
35567 35582
35584 35591
35593 35600
35614 35614
35618 35618
35621 35621
35642 35642
35657 35698
35701 35715
35717 35718
35720 35725
35727 35731
35733 35751
35754 35757
35759 35767
35769 35848
35850 35859
35861 35930
35932 35939
35941 35990
35994 36006
36009 36009
36011 36015
36018 36058
36061 36079
36087 36104
36106 36142
36144 36149
36151 36153
36167 36190
36192 36210
36212 36243
36246 36263
36272 36279
36281 36288
36290 36291
36293 36304
36307 36319
36323 36323
36325 36333
36339 36359
36364 36364
36370 36380
36382 36393
36398 36426
36428 36436
36438 36496
36499 36500
36503 36510
36512 36527
36532 36536
36538 36566
36568 36610
36612 36647
36649 36652
36654 36662
36664 36672
36676 36679
36685 36702
36704 36706
36708 36736
36738 36744
36746 36761
36763 36763
36766 36766
36771 36771
36775 36775
36778 36782
36784 36872
36874 36884
36886 36917
36919 36948
36950 36976
36978 36996
37010 37010
37012 37020
37023 37023
37025 37036
37038 37038
37051 37067
37070 37076
37078 37079
37081 37086
37088 37144
37146 37163
37165 37191
37193 37216
37220 37221
37223 37229
37234 37241
37243 37252
37254 37277
37279 37290
37292 37292
37295 37295
37297 37299
37306 37306
37308 37348
37356 37364
37366 37373
37375 37391
37394 37400
37403 37450
37452 37463
37465 37493
37495 37502
37504 37509
37511 37529
37531 37532
37534 37542
37545 37573
37575 37583
37587 37597
37599 37613
37615 37615
37617 37621
37624 37626
37628 37649
37651 37709
37711 37713
37715 37791
37793 37818
37820 37836
37838 37856
37858 37868
37870 37873
37875 37885
37889 37982
37984 37986
37988 37993
37997 38049
38051 38068
38070 38070
38072 38096
38098 38143
38145 38151
38153 38159
38162 38175
38177 38194
38196 38211
38213 38271
38273 38291
38293 38293
38295 38297
38299 38299
38303 38314
38316 38363
38365 38417
38419 38459
38461 38479
38482 38482
38484 38484
38488 38499
38501 38505
38508 38514
38516 38530
38532 38554
38556 38578
38580 38582
38584 38595
38597 38601
38603 38653
38655 38692
38695 38697
38699 38700
38703 38719
38721 38739
38741 38747
38749 38753
38755 38765
38767 38768
38770 38831
38833 38855
38857 38868
38871 38937
38939 38947
38949 38950
38952 38962
38966 38992
38995 39017
39019 39029
39031 39058
39060 39102
39104 39108
39110 39111
39113 39169
39171 39208
39210 39212
39214 39236
39238 39280
39283 39285
39288 39367
39369 39369
39371 39374
39376 39416
39418 39433
39435 39452
39455 39458
39460 39460
39462 39463
39466 39467
39470 39471
39474 39519
39523 39535
39537 39576
39578 39606
39609 39610
39613 39613
39616 39616
39618 39640
39645 39647
39649 39742
39750 39750
39758 39758
39779 39783
39787 39787
39793 39804
39806 39844
39846 39862
39865 39895
39897 39916
39918 39930
39932 39933
39936 39961
39963 39963
39965 39974
39977 40006
40011 40011
40015 40015
40017 40024
40029 40036
40041 40053
40055 40057
40059 40060
40062 40072
40074 40124
40126 40126
40128 40173
40175 40179
40183 40201
40203 40210
40212 40263
40265 40274
40276 40314
40317 40344
40346 40371
40373 40373
40380 40394
40396 40450
40452 40454
40456 40468
40470 40472
40474 40515
40517 40517
40520 40528
40530 40530
40532 40539
40541 40543
40545 40565
40567 40599
40601 40611
40613 40832
40834 40923
40925 40955
40957 40962
40964 40965
40967 40974
40976 40976
40978 40978
40980 41026
41028 41142
41145 41147
41150 41154
41156 41164
41168 41198
41205 41208
41213 41238
41241 41243
41245 41296
41299 41307
41310 41321
41332 41353
41355 41360
41362 41365
41367 41384
41386 41386
41388 41390
41392 41402
41404 41415
41418 41421
41423 41429
41431 41507
41509 41510
41512 41538
41540 41550
41557 41662
41664 41681
41683 41734
41736 41819
41821 41836
41838 41940
41942 41969
41971 41986
41988 42006
42008 42014
42016 42029
42033 42127
42129 42140
42142 42146
42148 42161
42163 42185
42198 42198
42200 42203
42205 42213
42217 42220
42222 42251
42254 42275
42277 42283
42285 42285
42287 42296
42299 42302
42304 42305
42308 42309
42311 42313
42315 42326
42328 42341
42344 42391
42393 42416
42418 42418
42420 42422
42424 42429
42431 42438
42440 42486
42488 42493
42495 42502
42504 42505
42507 42507
42510 42512
42514 42530
42532 42544
42546 42550
42552 42552
42554 42554
42556 42558
42560 42567
42570 42571
42574 42594
42596 42596
42598 42598
42603 42611
42613 42613
42615 42618
42620 42638
42644 42644
42647 42648
42650 42662
42664 42674
42676 42676
42679 42688
42690 42717
42719 42721
42723 42726
42728 42731
42733 42736
42738 42741
42744 42758
42760 42762
42766 42778
42780 42806
42808 42819
42821 42839
42841 42846
42853 42853
42857 42859
42862 42873
42876 42891
42894 42897
42901 42914
42917 42917
42919 42921
42924 42926
42929 42932
42935 42940
42943 42945
42948 42950
42953 42953
42955 42956
42959 42969
42971 42972
42974 42974
42976 42976
42978 42978
42981 42988
42990 43006
43008 43008
43010 43010
43012 43012
43014 43015
43017 43017
43019 43020
43023 43024
43027 43039
43042 43046
43049 43116
43118 43161
43166 43178
43180 43180
43182 43187
43189 43211
43213 43219
43221 43237
43239 43303
43305 43315
43317 43334
43336 43341
43344 43393
43395 43401
43403 43407
43409 43433
43435 43475
43477 43490
43492 43493
43495 43513
43515 43539
43541 43543
43545 43550
43552 43594
43612 43613
43615 43615
43619 43671
43673 43676
43679 43685
43687 43693
43695 43707
43709 43720
43722 43759
43761 43761
43763 43765
43767 43772
43774 43779
43781 43846
43848 43852
43854 43867
43869 43878
43880 43933
43935 43937
43939 43945
43948 43964
43966 43980
43983 44010
44012 44019
44021 44041
44043 44047
44053 44102
44104 44133
44136 44149
44151 44153
44155 44157
44159 44171
44173 44179
44181 44183
44185 44200
44202 44208
44210 44224
44226 44233
44235 44237
44239 44239
44241 44242
44245 44253
44255 44268
44270 44286
44288 44315
44317 44333
44335 44339
44342 44344
44347 44353
44355 44375
44378 44379
44381 44383
44385 44387
44389 44389
44391 44404
44406 44438
44440 44443
44445 44458
44460 44484
44488 44489
44491 44492
44494 44494
44498 44510
44512 44513
44517 44521
44524 44538
44540 44551
44553 44557
44559 44578
44582 44596
44598 44606
44608 44612
44614 44627
44629 44631
44633 44633
44635 44636
44639 44645
44652 44659
44670 44670
44678 44678
44681 44689
44732 44738
44740 44745
44749 44765
44768 44770
44772 44781
44784 44792
44794 44830
44833 44858
44862 44877
44879 44950
44953 44953
44956 44958
44960 44970
44972 44975
44977 44981
44983 45020
45022 45034
45036 45036
45038 45046
45049 45059
45061 45096
45100 45117
45119 45137
45140 45142
45144 45179
45182 45182
45185 45185
45187 45189
45191 45230
45232 45237
45241 45246
45248 45260
45262 45267
45269 45284
45286 45309
45311 45325
45327 45329
45331 45337
45339 45340
45342 45345
45347 45348
45350 45363
45365 45382
45384 45385
45388 45407
45409 45411
45413 45423
45425 45438
45440 45444
45446 45451
45453 45512
45514 45532
45534 45538
45542 45571
45573 45615
45617 45619
45622 45653
45655 45714
45716 45720
45722 45732
45734 45737
45739 45757
45759 45785
45787 45789
45791 45793
45795 45810
45812 45842
45844 45850
45852 45864
45866 45878
45883 45885
45887 45893
45895 45915
45917 45919
45921 45924
45926 46055
46057 46068
46070 46147
46149 46168
46171 46243
46245 46273
46276 46300
46302 46302
46305 46310
46313 46323
46325 46328
46330 46343
46345 46348
46350 46350
46352 46394
46396 46408
46410 46427
46429 46430
46432 46460
46463 46469
46473 46488
46521 46521
46523 46523
46528 46528
46530 46530
46534 46534
46541 46551
46553 46553
46555 46632
46637 46638
46641 46643
46648 46652
46654 46665
46667 46753
46755 46758
46760 46765
46767 46773
46775 46780
46782 46787
46789 46806
46808 46816
46818 46843
46845 46847
46849 46857
46859 46860
46865 46867
46874 46896
46898 46911
46913 46919
46924 46929
46931 46937
46939 46940
46945 46947
46949 46949
46951 46953
46956 46972
46974 46984
46986 46990
46992 47005
47007 47051
47053 47072
47074 47077
47079 47081
47084 47099
47101 47104
47106 47110
47113 47115
47117 47173
47175 47182
47184 47184
47188 47191
47193 47223
47227 47228
47230 47231
47236 47242
47244 47273
47275 47278
47280 47283
47285 47285
47287 47287
47290 47296
47298 47300
47302 47312
47314 47340
47344 47387
47389 47396
47399 47428
47430 47445
47447 47460
47463 47482
47484 47489
47496 47498
47501 47517
47519 47524
47526 47537
47540 47548
47550 47550
47558 47570
47573 47575
47577 47582
47585 47594
47596 47602
47604 47653
47664 47666
47668 47670
47672 47693
47695 47715
47718 47718
47721 47725
47727 47727
47729 47734
47736 47737
47739 47761
47764 47827
47831 47843
47846 47857
47859 47860
47863 47865
47867 47867
47871 47878
47882 47884
47886 47886
47888 47893
47897 47902
47904 47907
47909 47917
47919 47926
47928 47930
47933 47949
47952 47952
47954 47996
47998 48009
48011 48025
48027 48028
48030 48036
48039 48068
48070 48078
48082 48090
48092 48092
48094 48096
48098 48105
48108 48117
48119 48127
48129 48150
48153 48165
48168 48173
48179 48181
48183 48188
48191 48206
48208 48213
48215 48216
48218 48218
48220 48224
48226 48228
48232 48232
48234 48236
48238 48240
48242 48242
48244 48256
48258 48301
48304 48316
48318 48325
48327 48335
48337 48345
48347 48363
48365 48369
48371 48406
48408 48412
48416 48427
48429 48447
48450 48471
48473 48473
48477 48481
48483 48485
48488 48492
48494 48500
48503 48506
48508 48508
48510 48511
48514 48514
48516 48518
48521 48522
48525 48526
48529 48530
48532 48537
48539 48545
48548 48553
48555 48607
48610 48610
48612 48669
48671 48704
48706 48735
48737 48766
48768 48838
48845 48852
48854 48856
48862 48878
48880 48883
48889 48896
48901 48904
48917 48920
48929 48938
48941 48943
48945 48945
48947 48947
48949 48956
48958 48958
48960 48975
48977 48979
48981 48990
48995 49001
49004 49007
49009 49013
49015 49016
49018 49018
49020 49030
49032 49034
49036 49040
49042 49042
49044 49045
49047 49068
49071 49071
49074 49075
49078 49084
49086 49093
49097 49135
49137 49138
49140 49140
49142 49143
49145 49146
49149 49149
49152 49152
49158 49159
49161 49173
49175 49177
49179 49186
49188 49191
49193 49195
49197 49220
49222 49224
49226 49227
49229 49252
49256 49259
49261 49273
49275 49294
49296 49300
49302 49343
49345 49346
49348 49350
49352 49368
49370 49384
49386 49387
49389 49395
49398 49400
49404 49406
49410 49418
49426 49434
49439 49442
49444 49444
49446 49447
49450 49450
49453 49483
49485 49485
49488 49497
49500 49504
49508 49512
49515 49519
49524 49530
49533 49534
49537 49538
49542 49544
49546 49562
49564 49568
49571 49572
49575 49585
49587 49592
49595 49596
49599 49599
49601 49602
49609 49611
49613 49613
49615 49618
49620 49625
49627 49628
49631 49644
49646 49646
49648 49649
49654 49657
49661 49668
49671 49706
49708 49766
49768 49772
49774 49777
49786 49791
49796 49872
49882 49909
49913 49931
49935 49942
49944 49978
49980 50029
50031 50057
50059 50059
50062 50081
50084 50111
50115 50115
50117 50133
50135 50138
50141 50142
50144 50147
50149 50163
50165 50167
50169 50191
50194 50198
50200 50201
50203 50207
50209 50213
50215 50232
50234 50234
50236 50259
50261 50265
50267 50267
50269 50307
50309 50315
50317 50320
50322 50332
50334 50339
50341 50351
50353 50358
50360 50371
50375 50375
50377 50385
50389 50392
50396 50403
50405 50416
50419 50422
50424 50449
50452 50456
50459 50465
50467 50480
50483 50524
50526 50527
50530 50539
50541 50564
50566 50574
50577 50584
50586 50586
50588 50620
50622 50622
50626 50640
50642 50655
50657 50693
50695 50696
50698 50699
50701 50723
50725 50747
50749 50775
50777 50783
50785 50785
50789 50799
50801 50812
50814 50818
50820 50861
50863 50864
50867 50872
50874 50874
50876 50876
50878 50878
50880 50880
50882 50887
50892 50896
50900 50915
50917 50929
50932 50934
50936 50936
50938 50990
50992 51026
51035 51047
51049 51052
51054 51137
51139 51139
51144 51144
51146 51154
51156 51157
51160 51162
51165 51173
51175 51183
51185 51206
51208 51230
51232 51236
51238 51244
51246 51250
51253 51276
51278 51280
51282 51296
51298 51298
51300 51349
51351 51372
51380 51405
51407 51407
51409 51433
51435 51444
51446 51448
51452 51456
51459 51470
51472 51475
51478 51486
51489 51496
51498 51558
51560 51566
51568 51573
51577 51577
51579 51593
51595 51610
51612 51614
51616 51646
51648 51682
51685 51690
51692 51719
51721 51746
51748 51759
51761 51764
51766 51783
51785 51795
51797 51800
51802 51815
51817 51822
51824 51830
51832 51837
51839 51849
51851 51879
51881 51881
51883 51923
51925 51974
51976 52001
52004 52016
52019 52023
52025 52061
52063 52071
52073 52094
52096 52098
52100 52103
52105 52106
52108 52115
52117 52154
52156 52182
52184 52194
52196 52203
52205 52215
52217 52272
52274 52287
52289 52292
52294 52294
52298 52309
52311 52325
52327 52343
52345 52367
52369 52385
52387 52403
52405 52431
52433 52528
52530 52542
52544 52648
52651 52652
52654 52703
52705 52744
52746 52752
52754 52755
52757 52759
52761 52776
52778 52818
52822 52822
52824 52825
52828 52828
52832 52856
52858 52860
52862 52881
52883 52887
52889 52896
52898 52899
52904 52911
52914 52924
52926 52926
52928 52956
52958 52961
52963 52970
52972 52974
52977 52977
52979 52996
52998 53017
53019 53020
53022 53027
53029 53045
53047 53053
53055 53056
53058 53079
53081 53129
53137 53138
53140 53150
53153 53153
53158 53158
53160 53160
53162 53163
53166 53168
53170 53191
53193 53201
53203 53206
53208 53230
53232 53232
53234 53265
53270 53279
53281 53281
53283 53292
53295 53299
53301 53308
53310 53318
53322 53323
53325 53376
53379 53382
53385 53390
53392 53392
53394 53409
53411 53412
53415 53416
53418 53432
53434 53442
53444 53444
53447 53447
53449 53452
53454 53468
53471 53490
53492 53493
53496 53504
53506 53506
53508 53521
53525 53530
53532 53534
53536 53540
53542 53576
53578 53603
53605 53618
53620 53646
53648 53673
53677 53692
53694 53721
53725 53726
53730 53730
53732 53733
53736 53736
53739 53739
53742 53742
53745 53766
53768 53794
53797 53801
53803 53803
53805 53810
53812 53824
53826 53832
53834 53845
53847 53857
53859 53895
53898 53905
53908 53911
53913 53934
53936 53943
53945 53998
54000 54017
54019 54023
54025 54029
54033 54033
54035 54035
54037 54045
54047 54063
54068 54080
54082 54102
54104 54109
54111 54119
54121 54132
54134 54145
54147 54149
54151 54164
54166 54166
54168 54185
54187 54199
54202 54207
54209 54216
54218 54224
54226 54227
54229 54232
54235 54241
54244 54245
54248 54274
54276 54284
54287 54319
54321 54329
54331 54331
54333 54335
54337 54345
54347 54364
54367 54384
54386 54387
54393 54396
54398 54438
54440 54453
54455 54462
54464 54464
54466 54471
54475 54477
54479 54522
54524 54532
54536 54542
54544 54544
54547 54562
54564 54578
54580 54584
54586 54589
54593 54628
54630 54635
54637 54640
54642 54649
54651 54651
54656 54664
54666 54758
54760 54761
54768 54773
54775 54775
54780 54781
54784 54788
54790 54833
54835 54852
54854 54854
54856 54894
54896 54910
54912 54971
54973 54988
54990 55019
55021 55021
55025 55102
55104 55104
55106 55138
55141 55158
55160 55168
55171 55206
55208 55231
55233 55233
55236 55238
55240 55241
55243 55271
55274 55281
55283 55325
55328 55337
55339 55342
55344 55346
55348 55353
55357 55463
55465 55471
55473 55492
55495 55512
55516 55531
55533 55569
55571 55571
55576 55613
55616 55616
55620 55649
55652 55667
55672 55701
55703 55709
55711 55733
55735 55736
55738 55745
55747 55756
55759 55783
55785 55785
55787 55788
55790 55790
55795 55805
55807 55853
55855 55861
55864 55868
55872 55878
55880 55896
55898 55904
55906 55939
55941 55949
55951 55960
55962 55978
55980 56011
56014 56077
56079 56107
56112 56125
56127 56135
56137 56145
56147 56147
56149 56153
56157 56275
56277 56308
56310 56320
56322 56333
56335 56337
56339 56347
56349 56357
56359 56423
56425 56435
56437 56454
56458 56481
56483 56491
56493 56521
56523 56575
56577 56578
56580 56609
56611 56614
56617 56618
56620 56632
56634 56638
56640 56641
56643 56652
56654 56655
56657 56657
56659 56713
56715 56734
56736 56738
56740 56742
56745 56750
56752 56822
56824 56830
56832 56852
56854 56894
56896 56900
56902 56911
56913 56927
56929 56941
56943 56961
56963 56969
56971 57073
57076 57086
57088 57102
57106 57170
57172 57181
57183 57281
57283 57283
57285 57305
57310 57335
57337 57341
57343 57395
57397 57405
57407 57444
57446 57447
57452 57496
57498 57504
57506 57512
57514 57558
57560 57562
57564 57567
57569 57573
57575 57594
57596 57599
57601 57613
57615 57623
57625 57630
57632 57632
57634 57645
57647 57655
57657 57683
57685 57704
57706 57716
57718 57742
57744 57748
57750 57750
57752 57753
57755 57755
57757 57757
57759 57787
57789 57795
57797 57816
57818 57825
57827 57829
57832 57846
57848 57874
57876 57897
57899 57904
57906 57918
57921 57928
57930 57949
57951 57955
57957 57965
57967 57989
57992 58009
58011 58055
58057 58065
58067 58077
58079 58115
58117 58169
58172 58181
58183 58188
58190 58190
58194 58303
58305 58379
58381 58416
58418 58429
58431 58435
58438 58438
58440 58496
58498 58544
58546 58569
58575 58633
58635 58635
58639 58652
58654 58686
58688 58696
58698 58713
58715 58766
58768 58799
58801 58801
58803 58804
58806 58820
58822 58827
58829 58850
58852 58869
58871 58880
58882 58883
58886 58891
58893 58898
58901 58923
58925 58949
58951 58967
58969 58978
58980 59001
59004 59026
59033 59047
59050 59052
59054 59057
59059 59066
59068 59092
59096 59111
59114 59156
59158 59161
59163 59173
59176 59203
59206 59221
59223 59228
59230 59231
59233 59278
59280 59281
59283 59290
59292 59294
59299 59307
59309 59309
59311 59355
59357 59383
59385 59387
59389 59393
59395 59409
59411 59414
59416 59417
59419 59425
59427 59436
59438 59444
59446 59491
59493 59504
59506 59509
59511 59517
59519 59573
59575 59595
59599 59599
59601 59601
59603 59643
59645 59661
59663 59680
59682 59752
59754 59757
59759 59767
59769 59769
59771 59774
59776 59785
59787 59805
59807 59807
59809 59809
59812 59821
59823 59856
59858 59892
59894 59901
59904 59919
59921 59930
59932 59949
59951 59979
59982 59999
60002 60006
60008 60025
60027 60030
60032 60036
60038 60070
60072 60082
60084 60089
60091 60097
60099 60101
60103 60130
60132 60158
60160 60170
60172 60178
60180 60192
60194 60197
60200 60215
60218 60221
60223 60225
60227 60252
60255 60265
60268 60274
60276 60307
60309 60337
60339 60405
60407 60422
60424 60433
60436 60458
60460 60476
60478 60609
60611 60614
60616 60672
60674 60761
60763 60787
60790 60812
60814 60826
60828 60840
60842 60861
60863 60884
60887 60890
60893 60913
60915 60927
60929 60930
60932 60932
60934 61018
61021 61029
61031 61048
61050 61058
61061 61068
61070 61091
61093 61095
61097 61101
61103 61103
61108 61134
61136 61140
61142 61160
61162 61166
61168 61191
61193 61216
61218 61227
61229 61230
61236 61236
61239 61245
61247 61261
61263 61263
61265 61272
61274 61292
61294 61309
61311 61327
61329 61340
61342 61378
61380 61385
61387 61411
61413 61432
61435 61435
61437 61438
61440 61451
61453 61542
61544 61552
61554 61558
61561 61629
61632 61635
61637 61637
61646 61650
61652 61652
61654 61655
61657 61657
61662 61663
61665 61669
61671 61673
61676 61690
61692 61710
61712 61730
61732 61736
61738 61748
61750 61757
61764 61769
61771 61774
61776 61808
61810 61863
61866 61866
61868 61870
61873 61916
61918 61929
61931 61931
61934 61934
61937 61939
61942 61942
61944 61946
61948 61950
61964 61965
61967 61970
61972 61980
61983 62004
62006 62006
62008 62034
62036 62045
62047 62069
62071 62072
62074 62078
62080 62080
62082 62086
62088 62089
62091 62091
62093 62093
62095 62103
62105 62112
62114 62139
62142 62142
62146 62148
62157 62158
62161 62163
62165 62181
62183 62190
62192 62192
62195 62196
62198 62207
62209 62211
62213 62219
62221 62227
62234 62234
62236 62236
62239 62244
62248 62252
62255 62266
62269 62269
62271 62290
62292 62293
62295 62301
62304 62312
62315 62318
62320 62328
62330 62359
62362 62363
62368 62368
62371 62403
62405 62406
62408 62429
62431 62460
62462 62496
62498 62505
62507 62510
62513 62514
62516 62516
62519 62519
62521 62522
62524 62556
62558 62568
62570 62598
62600 62611
62613 62614
62619 62619
62621 62623
62625 62636
62638 62643
62645 62650
62652 62656
62658 62666
62669 62681
62685 62688
62692 62692
62696 62696
62698 62699
62701 62720
62722 62722
62724 62724
62726 62728
62731 62746
62757 62760
62762 62762
62764 62771
62774 62787
62789 62791
62793 62801
62806 62809
62812 62813
62819 62819
62821 62821
62823 62823
62826 62829
62831 62836
62840 62840
62843 62849
62851 62855
62857 62857
62859 62859
62861 62863
62865 62875
62878 62884
62886 62889
62891 62895
62897 62916
62919 62922
62926 62926
62928 62943
62946 62961
62968 62974
62976 62979
62984 62987
62989 62991
62993 63010
63012 63013
63016 63019
63023 63031
63033 63038
63041 63042
63044 63047
63049 63050
63053 63070
63077 63082
63084 63096
63103 63109
63111 63112
63114 63127
63130 63138
63144 63152
63154 63154
63156 63159
63163 63163
63165 63167
63169 63169
63171 63185
63187 63201
63203 63206
63214 63261
63264 63265
63268 63280
63283 63286
63288 63288
63291 63305
63307 63356
63359 63370
63372 63382
63384 63392
63394 63406
63408 63416
63418 63423
63425 63436
63438 63459
63461 63466
63468 63468
63471 63483
63485 63487
63489 63501
63503 63507
63510 63516
63518 63519
63521 63521
63524 63554
63556 63557
63559 63564
63568 63571
63573 63577
63583 63583
63596 63599
63601 63601
63604 63613
63615 63616
63618 63655
63657 63681
63685 63685
63689 63689
63691 63696
63699 63703
63705 63718
63720 63775
63778 63779
63782 63786
63788 63796
63798 63798
63801 63809
63811 63815
63818 63821
63823 63827
63830 63830
63832 63841
63844 63884
63886 63891
63893 63904
63907 63908
63912 63927
63929 63934
63937 63938
63941 63941
63943 63945
63947 63956
63958 63959
63961 63963
63965 63970
63972 63993
63995 63995
63997 63999
64001 64006
64010 64010
64012 64014
64016 64040
64042 64042
64044 64069
64071 64073
64076 64077
64079 64079
64081 64082
64085 64085
64087 64088
64090 64090
64093 64094
64097 64098
64100 64104
64107 64107
64112 64115
64117 64117
64119 64136
64138 64153
64155 64176
64180 64181
64183 64193
64195 64195
64199 64225
64227 64230
64232 64238
64244 64244
64246 64262
64266 64271
64273 64292
64294 64305
64307 64321
64323 64324
64328 64328
64330 64339
64342 64343
64345 64358
64360 64361
64363 64399
64401 64402
64404 64404
64411 64422
64425 64431
64434 64436
64438 64438
64440 64450
64454 64470
64473 64475
64478 64482
64484 64487
64489 64503
64505 64505
64507 64508
64510 64510
64515 64515
64522 64529
64531 64537
64539 64540
64542 64545
64547 64548
64551 64556
64559 64564
64566 64571
64576 64576
64579 64584
64587 64588
64590 64600
64604 64604
64606 64607
64610 64627
64629 64663
64665 64670
64673 64679
64681 64710
64712 64731
64733 64749
64751 64781
64783 64788
64790 64801
64803 64816
64818 64826
64828 64844
64847 64852
64854 64861
64863 64904
64906 64922
64925 64934
64936 64953
64955 64957
64959 64964
64966 64986
64988 65000
65002 65008
65010 65016
65019 65020
65022 65045
65047 65047
65049 65049
65054 65059
65061 65062
65065 65071
65073 65085
65087 65090
65092 65094
65096 65096
65099 65106
65108 65114
65116 65116
65118 65124
65126 65126
65128 65131
65133 65134
65137 65140
65142 65143
65146 65147
65149 65149
65155 65163
65165 65170
65177 65177
65182 65185
65189 65190
65192 65192
65195 65195
65197 65197
65200 65201
65206 65206
65208 65210
65219 65229
65238 65248
65250 65256
65258 65258
65260 65260
65262 65266
65268 65269
65271 65272
65276 65277
65279 65294
65296 65296
65301 65302
65304 65304
65309 65309
65311 65312
65322 65327
65330 65331
65333 65343
65345 65347
65349 65354
65357 65360
65362 65363
65365 65365
65370 65370
65374 65382
65386 65387
65389 65393
65400 65400
65403 65403
65410 65410
65412 65412
65414 65416
65418 65422
65428 65428
65430 65431
65436 65437
65439 65439
65441 65441
65444 65444
65451 65451
65454 65454
65459 65460
65472 65477
65480 65480
65482 65482
65488 65488
65490 65490
65492 65492
65495 65495
65500 65505
65508 65513
65516 65516
65521 65529
65531 65534
65536 65536
65541 65547
65559 65559
65564 65567
65571 65572
65575 65578
65582 65582
65584 65594
65597 65598
65607 65607
65611 65611
65613 65614
65616 65617
65625 65625
65630 65649
65652 65653
65658 65659
65661 65661
65664 65667
65673 65673
65675 65675
65677 65677
65682 65687
65689 65691
65693 65694
65698 65699
65703 65703
65705 65705
65707 65707
65712 65712
65718 65725
65728 65729
65737 65737
65741 65741
65743 65745
65747 65748
65750 65750
65754 65755
65761 65761
65766 65769
65772 65772
65774 65776
65778 65778
65780 65783
65788 65796
65799 65802
65807 65817
65819 65821
65825 65828
65854 65863
65866 65872
65874 65883
65885 65885
65916 65927
65929 65932
65934 65937
65940 65941
65946 65950
65952 65952
65954 65957
65960 65963
65969 65976
65978 65983
65985 65995
65997 65998
66000 66001
66003 66013
66017 66021
66023 66023
66029 66030
66034 66038
66041 66048
66050 66059
66061 66061
66063 66075
66077 66079
66081 66081
66083 66088
66090 66102
66104 66104
66107 66107
66109 66109
66112 66116
66118 66118
66122 66126
66128 66129
66132 66135
66140 66141
66143 66145
66147 66154
66156 66157
66161 66162
66169 66170
66174 66175
66177 66178
66181 66181
66183 66186
66188 66188
66191 66193
66195 66203
66206 66207
66209 66211
66213 66218
66223 66224
66227 66228
66233 66233
66235 66245
66250 66253
66255 66256
66258 66265
66268 66271
66273 66274
66279 66279
66281 66281
66283 66283
66285 66285
66287 66287
66289 66297
66303 66305
66308 66321
66324 66324
66326 66328
66330 66379
66381 66391
66394 66397
66400 66402
66406 66415
66417 66417
66419 66420
66422 66423
66425 66425
66428 66453
66456 66457
66460 66461
66474 66486
66489 66508
66510 66523
66528 66538
66541 66543
66545 66596
66598 66598
66603 66605
66607 66610
66612 66625
66629 66630
66634 66634
66636 66638
66640 66643
66654 66692
66694 66719
66721 66722
66725 66725
66729 66729
66732 66742
66744 66745
66747 66747
66758 66759
66761 66763
66765 66766
66770 66771
66773 66774
66776 66777
66784 66785
66794 66794
66796 66804
66808 66810
66812 66821
66823 66824
66828 66830
66842 66847
66855 66855
66857 66857
66862 66863
66865 66865
66867 66867
66869 66877
66879 66885
66887 66892
66895 66895
66899 66899
66901 66907
66920 66924
66926 66926
66935 66936
66940 66965
66969 66984
66986 66986
66988 66992
66994 66998
67000 67000
67005 67005
67007 67007
67009 67011
67016 67019
67022 67022
67025 67031
67033 67035
67037 67040
67042 67047
67049 67051
67056 67057
67059 67061
67064 67111
67114 67121
67123 67123
67125 67128
67130 67148
67150 67170
67172 67174
67176 67191
67193 67211
67213 67218
67220 67276
67280 67285
67288 67292
67295 67299
67302 67320
67322 67326
67328 67341
67345 67345
67347 67348
67351 67351
67353 67356
67358 67361
67363 67366
67368 67401
67413 67420
67424 67424
67426 67430
67436 67436
67439 67442
67444 67444
67446 67446
67448 67448
67450 67450
67452 67454
67456 67456
67458 67459
67461 67462
67466 67466
67468 67475
67477 67482
67485 67487
67489 67491
67507 67507
67511 67521
67525 67535
67537 67542
67544 67554
67556 67563
67565 67566
67573 67577
67580 67580
67590 67591
67594 67594
67596 67596
67598 67600
67602 67604
67606 67681
67683 67684
67686 67686
67691 67691
67693 67696
67698 67703
67705 67706
67708 67716
67718 67732
67735 67762
67765 67765
67767 67767
67769 67769
67771 67775
67777 67783
67790 67793
67795 67799
67801 67804
67806 67806
67808 67821
67823 67824
67826 67826
67828 67828
67830 67830
67833 67840
67846 67847
67850 67850
67855 67868
67870 67886
67888 67892
67898 67903
67905 67910
67918 67918
67920 67920
67924 67924
67929 67949
67951 67959
67965 67985
67988 68006
68008 68040
68042 68044
68048 68048
68051 68052
68054 68057
68066 68068
68073 68073
68075 68075
68077 68078
68080 68082
68084 68085
68088 68120
68123 68128
68130 68161
68163 68164
68166 68166
68168 68170
68183 68184
68186 68188
68193 68193
68197 68198
68206 68206
68251 68251
68253 68253
68260 68260
68269 68276
68282 68282
68284 68285
68288 68288
68298 68298
68301 68302
68305 68308
68310 68313
68315 68321
68326 68326
68328 68329
68333 68335
68339 68342
68347 68347
68350 68351
68357 68367
68372 68373
68377 68378
68390 68391
68394 68394
68396 68398
68400 68406
68415 68418
68424 68424
68426 68426
68442 68443
68447 68450
68453 68453
68458 68458
68463 68465
68470 68474
68478 68479
68484 68485
68493 68494
68496 68510
68512 68513
68515 68521
68523 68523
68529 68530
68550 68551
68565 68567
68572 68572
68574 68576
68586 68590
68592 68595
68604 68605
68607 68608
68610 68610
68614 68614
68616 68617
68620 68629
68641 68642
68644 68647
68652 68652
68657 68657
68662 68663
68667 68667
68678 68678
68684 68686
68692 68692
68704 68704
68712 68712
68716 68723
68727 68727
68753 68764
68766 68769
68771 68772
68774 68774
68777 68778
68780 68789
68792 68795
68797 68800
68802 68802
68807 68812
68814 68814
68820 68821
68825 68827
68829 68829
68831 68835
68837 68837
68839 68839
68841 68843
68846 68863
68866 68868
68870 68887
68891 68902
68904 68907
68909 68910
68912 68912
68915 68915
68919 68919
68921 68922
68925 68929
68931 68931
68933 68934
68939 68939
68941 68942
68946 68948
68950 68952
68957 68960
68963 68972
68977 68977
68979 68989
68991 68991
68993 68993
68997 68997
68999 69008
69012 69012
69014 69017
69019 69021
69023 69024
69028 69030
69034 69034
69037 69039
69047 69053
69055 69058
69060 69063
69065 69069
69071 69073
69075 69076
69080 69080
69082 69083
69087 69088
69090 69093
69095 69099
69101 69110
69116 69117
69121 69121
69124 69128
69130 69131
69133 69134
69136 69138
69140 69140
69142 69142
69144 69148
69152 69167
69171 69176
69180 69181
69183 69184
69187 69190
69192 69193
69195 69195
69197 69201
69204 69212
69216 69216
69218 69218
69222 69223
69229 69229
69231 69235
69238 69246
69248 69248
69263 69264
69273 69279
69285 69287
69290 69291
69293 69294
69298 69299
69308 69308
69319 69319
69325 69327
69341 69342
69347 69347
69350 69352
69355 69355
69357 69357
69365 69366
69369 69369
69371 69372
69377 69378
69381 69389
69391 69391
69395 69395
69397 69406
69409 69410
69412 69413
69416 69416
69419 69420
69422 69422
69424 69431
69438 69438
69445 69445
69452 69452
69455 69455
69458 69458
69470 69471
69482 69483
69487 69492
69495 69505
69507 69508
69510 69512
69514 69516
69520 69521
69527 69528
69530 69531
69533 69533
69535 69544
69547 69548
69552 69553
69558 69586
69593 69593
69599 69601
69603 69604
69609 69611
69614 69614
69617 69617
69623 69623
69625 69625
69627 69629
69631 69634
69636 69639
69641 69647
69649 69660
69663 69675
69677 69683
69686 69703
69705 69706
69708 69720
69722 69722
69724 69724
69726 69742
69745 69746
69748 69751
69753 69755
69757 69757
69759 69789
69795 69802
69806 69811
69817 69819
69822 69824
69828 69828
69832 69833
69835 69840
69843 69846
69848 69850
69856 69857
69859 69859
69861 69861
69864 69864
69866 69866
69868 69869
69871 69871
69875 69877
69882 69882
69886 69887
69889 69889
69891 69893
69895 69896
69898 69908
69910 69912
69916 69918
69920 69927
69929 69930
69932 69934
69936 69936
69939 69942
69956 69956
69958 69963
69965 69970
69972 69975
69983 69986
69989 69989
69994 69994
69996 69996
69999 70006
70013 70013
70017 70017
70021 70023
70028 70031
70033 70034
70037 70037
70040 70041
70043 70043
70049 70050
70053 70053
70055 70061
70063 70063
70067 70070
70073 70074
70076 70080
70084 70084
70088 70090
70094 70094
70096 70096
70098 70100
70104 70110
70114 70117
70119 70123
70125 70128
70130 70132
70135 70145
70150 70150
70153 70153
70157 70164
70169 70170
70172 70177
70179 70184
70187 70196
70199 70200
70202 70213
70215 70215
70219 70219
70222 70222
70224 70225
70227 70227
70232 70235
70242 70244
70246 70246
70257 70258
70264 70267
70269 70287
70289 70296
70299 70300
70302 70302
70304 70306
70308 70309
70311 70311
70313 70313
70317 70317
70320 70320
70322 70324
70326 70328
70331 70339
70341 70348
70351 70353
70355 70355
70358 70363
70366 70381
70383 70388
70391 70400
70402 70405
70407 70410
70418 70419
70421 70421
70423 70423
70425 70426
70428 70429
70431 70440
70443 70447
70449 70453
70457 70457
70459 70461
70463 70464
70466 70471
70474 70475
70477 70477
70484 70485
70487 70493
70495 70504
70507 70510
70512 70513
70515 70518
70520 70530
70534 70534
70536 70542
70545 70548
70550 70569
70571 70581
70583 70583
70586 70586
70588 70592
70594 70595
70598 70599
70602 70603
70606 70606
70608 70614
70616 70619
70623 70623
70626 70628
70630 70630
70632 70640
70642 70648
70650 70650
70652 70660
70663 70668
70670 70677
70679 70679
70682 70683
70689 70693
70698 70698
70700 70704
70709 70711
70713 70715
70718 70728
70730 70731
70733 70733
70737 70737
70739 70740
70743 70772
70774 70774
70777 70777
70779 70779
70781 70782
70784 70792
70798 70798
70800 70809
70811 70812
70814 70817
70819 70827
70829 70832
70834 70864
70866 70867
70869 70869
70871 70873
70876 70879
70881 70884
70886 70886
70889 70891
70893 70897
70900 70901
70903 70909
70911 70917
70920 70924
70928 70929
70931 70940
70942 70942
70946 70950
70952 70953
70955 70955
70958 70958
70960 70967
70970 70975
70979 70983
70985 70987
70989 70989
70993 70999
71001 71007
71009 71010
71013 71015
71020 71025
71029 71029
71031 71032
71038 71041
71044 71058
71067 71090
71092 71092
71098 71098
71101 71103
71106 71108
71110 71112
71114 71148
71150 71169
71171 71171
71174 71184
71186 71199
71201 71201
71203 71204
71206 71210
71212 71224
71226 71229
71231 71231
71234 71237
71244 71245
71248 71259
71264 71331
71335 71348
71350 71352
71354 71354
71356 71357
71361 71363
71365 71365
71367 71372
71375 71387
71389 71397
71400 71406
71410 71410
71412 71415
71420 71420
71424 71426
71432 71436
71439 71441
71443 71447
71450 71450
71459 71459
71462 71466
71468 71469
71471 71471
71473 71492
71494 71495
71500 71501
71503 71504
71507 71508
71510 71510
71512 71512
71514 71525
71530 71533
71536 71536
71538 71542
71544 71607
71610 71611
71614 71615
71617 71618
71620 71621
71623 71627
71630 71630
71633 71647
71650 71655
71665 71681
71686 71688
71691 71694
71698 71700
71702 71706
71708 71709
71712 71715
71718 71719
71721 71722
71726 71731
71733 71734
71736 71748
71750 71765
71769 71770
71772 71773
71776 71789
71797 71797
71801 71801
71803 71803
71805 71807
71809 71811
71815 71815
71818 71827
71829 71829
71834 71854
71856 71856
71858 71858
71860 71866
71868 71894
71896 71897
71899 71909
71911 71913
71916 71916
71920 71920
71923 71949
71951 71956
71958 71968
71970 71972
71977 71977
71986 71988
71993 71994
71998 71998
72004 72008
72010 72012
72015 72034
72036 72041
72049 72049
72052 72054
72057 72057
72059 72059
72065 72068
72071 72071
72074 72075
72079 72082
72084 72084
72087 72104
72106 72106
72108 72111
72118 72125
72130 72134
72137 72137
72143 72149
72151 72151
72154 72155
72162 72164
72166 72167
72169 72173
72176 72176
72178 72178
72180 72180
72194 72196
72198 72198
72202 72203
72208 72209
72211 72225
72227 72235
72242 72242
72254 72262
72264 72274
72276 72293
72295 72311
72313 72313
72318 72327
72329 72330
72333 72336
72340 72347
72350 72351
72356 72358
72360 72360
72362 72363
72365 72373
72376 72376
72378 72380
72383 72383
72385 72385
72389 72391
72393 72393
72395 72402
72405 72424
72426 72431
72434 72461
72463 72469
72478 72513
72521 72521
72523 72523
72525 72533
72536 72541
72545 72546
72548 72553
72556 72556
72558 72562
72564 72564
72566 72572
72585 72586
72588 72590
72594 72595
72597 72598
72603 72603
72608 72608
72611 72611
72613 72613
72615 72615
72617 72625
72627 72630
72633 72633
72635 72641
72644 72645
72648 72650
72669 72675
72679 72679
72687 72688
72699 72706
72711 72712
72723 72724
72726 72726
72728 72729
72734 72735
72737 72737
72743 72743
72745 72748
72752 72752
72754 72754
72756 72757
72762 72762
72769 72771
72779 72779
72782 72787
72789 72791
72796 72798
72800 72802
72804 72817
72826 72828
72830 72830
72832 72833
72836 72838
72840 72843
72845 72848
72850 72852
72854 72856
72858 72865
72867 72869
72873 72877
72879 72879
72881 72884
72888 72888
72890 72890
72893 72893
72898 72898
72900 72901
72905 72908
72910 72912
72914 72915
72926 72926
72928 72930
72934 72934
72945 72947
72952 72955
72957 72969
72972 72973
72980 72983
72985 72985
72995 72995
72998 72999
73001 73001
73003 73003
73005 73005
73015 73015
73017 73017
73019 73041
73045 73059
73061 73064
73067 73067
73069 73079
73082 73083
73088 73089
73091 73092
73095 73096
73098 73098
73104 73104
73114 73115
73117 73117
73119 73122
73126 73126
73128 73129
73138 73140
73142 73146
73152 73152
73157 73157
73159 73161
73164 73165
73168 73168
73170 73170
73173 73178
73189 73190
73202 73202
73213 73213
73218 73221
73251 73252
73261 73261
73288 73288
73300 73300
73313 73313
73320 73320
73323 73324
73326 73326
73330 73333
73342 73342
73395 73395
73410 73410
73412 73412
73414 73414
73420 73423
73435 73436
73451 73452
73454 73454
73480 73480
73483 73484
73488 73489
73491 73492
73499 73499
73501 73501
73513 73513
73525 73525
73529 73530
73533 73533
73535 73537
73539 73540
73548 73548
73553 73553
73555 73556
73567 73567
73572 73572
73574 73574
73576 73576
73579 73579
73581 73582
73584 73585
73594 73594
73596 73596
73598 73598
73618 73618
73650 73650
73653 73657
73659 73659
73663 73663
73665 73666
73675 73676
73697 73697
73707 73710
73712 73714
73717 73717
73725 73725
73732 73732
73740 73740
73743 73743
73750 73754
73761 73762
73770 73816
73818 73837
73842 73846
73849 73850
73870 73870
73875 73875
73878 73879
73885 73886
73895 73896
73906 73906
73910 73910
73912 73916
73922 73925
73927 73943
73952 73955
73957 73957
73960 73962
73965 73965
73968 73968
73973 73973
73980 73980
73985 73985
74026 74027
74033 74035
74046 74046
74062 74063
74069 74069
74071 74071
74074 74074
74079 74082
74086 74086
74090 74090
74092 74092
74098 74099
74102 74102
74111 74111
74115 74120
74125 74125
74144 74144
74148 74148
74152 74157
74159 74160
74162 74164
74166 74167
74174 74174
74178 74179
74181 74182
74184 74185
74203 74206
74209 74210
74219 74219
74222 74222
74267 74267
74270 74276
74280 74286
74291 74291
74295 74297
74299 74300
74302 74302
74306 74307
74310 74311
74313 74313
74318 74330
74341 74343
74347 74347
74352 74352
74357 74358
74361 74361
74367 74367
74379 74379
74384 74384
74392 74401
74403 74404
74410 74414
74417 74418
74420 74424
74430 74430
74438 74441
74444 74446
74451 74458
74460 74461
74463 74463
74466 74467
74470 74473
74479 74479
74485 74488
74490 74491
74501 74503
74505 74507
74509 74512
74524 74528
74531 74532
74541 74541
74543 74543
74546 74546
74548 74550
74562 74562
74566 74567
74576 74577
74579 74579
74581 74586
74607 74608
74610 74610
74612 74612
74615 74615
74621 74624
74626 74627
74629 74631
74637 74638
74641 74641
74648 74648
74662 74662
74667 74667
74680 74683
74687 74689
74696 74696
74703 74703
74707 74707
74709 74710
74712 74715
74717 74719
74735 74735
74749 74749
74758 74758
74762 74762
74764 74764
74768 74769
74772 74779
74781 74782
74784 74785
74789 74789
74792 74792
74795 74795
74797 74797
74799 74803
74805 74810
74812 74812
74816 74816
74818 74824
74826 74836
74839 74839
74842 74842
74847 74847
74854 74856
74860 74860
74865 74865
74887 74887
74890 74890
74903 74905
74913 74913
74917 74918
74923 74923
74929 74929
74931 74932
74939 74939
74957 74957
74960 74960
74965 74965
74970 74971
74977 74978
74980 74980
74982 74982
74992 74992
74996 74996
74998 74998
75006 75006
75012 75012
75018 75018
75027 75028
75032 75034
75038 75038
75041 75041
75053 75053
75055 75055
75058 75058
75063 75063
75065 75065
75069 75069
75074 75076
75078 75078
75080 75080
75082 75082
75084 75086
75088 75088
75099 75102
75105 75108
75110 75111
75125 75132
75134 75136
75147 75147
75159 75170
75173 75173
75176 75176
75179 75182
75185 75188
75191 75191
75193 75193
75195 75197
75209 75209
75212 75216
75219 75220
75223 75223
75228 75231
75234 75234
75240 75240
75244 75244
75273 75273
75285 75285
75287 75287
75313 75314
75319 75319
75327 75327
75329 75333
75341 75341
75343 75343
75348 75351
75362 75362
75364 75364
75366 75368
75370 75371
75373 75374
75377 75377
75381 75384
75387 75387
75389 75389
75396 75396
75412 75423
75425 75427
75433 75434
75442 75442
75445 75448
75450 75450
75455 75459
75461 75461
75465 75466
75473 75477
75480 75481
75483 75486
75490 75490
75493 75498
75507 75510
75512 75514
75516 75517
75531 75532
75536 75536
75545 75545
75549 75550
75553 75553
75568 75568
75572 75572
75593 75593
75596 75597
75612 75614
75617 75621
75628 75628
75646 75646
75648 75648
75688 75688
75693 75693
75695 75696
75708 75709
75731 75731
75748 75749
75758 75758
75760 75760
75765 75767
75769 75769
75771 75771
75778 75780
75782 75783
75791 75791
75796 75796
75806 75806
75837 75839
75841 75841
75845 75845
75853 75853
75855 75855
75863 75863
75874 75889
75906 75906
75914 75914
75920 75920
75925 75925
75936 75936
75944 75944
75947 75957
75972 75973
75977 75977
75979 75980
75985 75985
75987 75987
75995 75997
75999 76000
76006 76006
76009 76010
76019 76019
76023 76023
76027 76027
76049 76050
76069 76069
76071 76071
76073 76073
76079 76079
76087 76087
76092 76092
76096 76096
76098 76099
76112 76112
76114 76114
76116 76116
76153 76154
76163 76163
76169 76169
76199 76199
76210 76210
76221 76221
76224 76224
76243 76245
76254 76254
76257 76257
76323 76323
76358 76358
76360 76360
76374 76374
76379 76379
76383 76383
76388 76389
76407 76408
76475 76476
76480 76481
76495 76495
76549 76549
76552 76552
76554 76554
76556 76556
76560 76560
76564 76564
76567 76567
76571 76571
76595 76595
76601 76601
76614 76614
76660 76662
76691 76691
76702 76702
76704 76706
76710 76710
76737 76737
76741 76741
76760 76760
76763 76763
76767 76767
76769 76769
76805 76805
76809 76809
76836 76836
76849 76849
76875 76875
76983 76983
77019 77019
77028 77029
77031 77031
77046 77048
77051 77051
77062 77062
77068 77068
77208 77208
77210 77210
77221 77221
77232 77232
77240 77240
77242 77242
77271 77272
77274 77274
77315 77315
77318 77318
77320 77320
77323 77323
77328 77328
77331 77331
77356 77356
77381 77381
77407 77407
77410 77411
77462 77462
77467 77467
77479 77479
77482 77482
77501 77501
77504 77504
77536 77540
77547 77547
77560 77562
77580 77580
77582 77582
77596 77596
77608 77608
77620 77620
77622 77622
77646 77646
77649 77649
77655 77656
77658 77659
77692 77694
77700 77702
77746 77746
77748 77748
77752 77752
77755 77755
77757 77757
77765 77766
77776 77776
77779 77779
77781 77781
77793 77798
77800 77800
77817 77818
77829 77830
77844 77846
77881 77881
77884 77884
77898 77898
77909 77909
77922 77922
77924 77924
77926 77926
77952 77957
77960 77961
77964 77964
77972 77972
77983 77984
77992 77992
77994 77994
77996 77996
77999 78003
78013 78013
78015 78016
78029 78029
78046 78046
78048 78048
78062 78062
78071 78074
78089 78089
78093 78093
78132 78132
78138 78139
78202 78202
78204 78204
78228 78229
78243 78245
78316 78316
78325 78325
78328 78328
78364 78364
78373 78373
78381 78381
78394 78394
78421 78422
78492 78493
78524 78524
78527 78527
78533 78533
78543 78544
78546 78546
78549 78551
78553 78553
78560 78560
78575 78577
78579 78586
78588 78597
78600 78602
78611 78611
78614 78614
78624 78624
78629 78629
78636 78637
78665 78665
78669 78669
78687 78687
78693 78693
78719 78719
78722 78724
78727 78728
78734 78738
78756 78757
78761 78761
78763 78763
78765 78765
78769 78769
78781 78781
78784 78785
78788 78793
78795 78798
78800 78800
78812 78816
78821 78822
78831 78831
78845 78845
78861 78862
78876 78890
78892 78893
78908 78908
78910 78910
78917 78918
78927 78927
78938 78938
78940 78940
78953 78953
78976 78976
79001 79001
79004 79007
79016 79018
79022 79022
79027 79034
79037 79039
79052 79052
79055 79055
79057 79058
79060 79063
79065 79066
79077 79082
79089 79090
79095 79095
79097 79102
79104 79108
79110 79110
79112 79112
79114 79114
79119 79126
79128 79128
79131 79133
79135 79135
79141 79141
79146 79146
79148 79148
79150 79151
79154 79154
79165 79165
79187 79187
79189 79189
79204 79204
79243 79243
79264 79264
79268 79268
79270 79270
79317 79317
79326 79326
79334 79334
79381 79381
79383 79383
79394 79394
79397 79397
79404 79404
79439 79439
79459 79460
79462 79464
79524 79524
79530 79530
79543 79543
79562 79562
79578 79578
79611 79611
79621 79621
79637 79637
79643 79643
79654 79654
79689 79689
79691 79691
79722 79722
79805 79805
79842 79842
79906 79906
79959 79959
79979 79982
80864 80864
80900 84298
84300 84989
84991 85412
85416 85419
85423 85426
85430 85433
85437 85440
85444 85447
85451 85456
85459 85463
85466 85470
85473 85477
85480 85484
85487 85491
85494 85495
85497 85497
85500 85500
85503 85503
85506 85506
85509 85509
85512 85512
85514 85792
85794 86944
86946 88007
88013 88015
88017 88035
88100 88100
89001 89007
90000 90057
90059 90060
90062 90063
90065 90102
90200 90202
90209 90215
90230 90230
98534 98534
99999 99999
100012 100012
100014 100014
100018 100018
100024 100024
149996 150058
150060 150063
150066 150163
150165 150238
150241 150300
150310 150346
150350 150350
150360 150367
150380 150388
150390 150391
150400 150404
150410 150411
150420 150422
150430 150431
150440 150441
150450 150451
150460 150461
150480 150511
150515 150567
150600 150600
150700 150709
150800 150804
152726 152727
160064 160067
200301 200302
200305 200309
200650 200653
200920 200943
201000 201072
201100 201101
201107 201107
201120 201145
201160 201168
201200 201201
201480 201486
]]

-- Shared live picker for spell fields, spell lists and configurable actions.
do
local E=EpochModsStormscion
local U=E and E.ResourceConfigUI
if not U then return end
local COLUMNS, ROWS, LIMIT, BATCH = 3, 5, 96, 700
local PAGE_SIZE=COLUMNS*ROWS
local WIDTH,HEIGHT=704,278
local CELL_WIDTH=224
local QUESTION = [[Interface\Icons\INV_Misc_QuestionMark]]
local popup

local function repaint(frame, status)
    local pages=math.max(1,math.ceil(#frame.results/PAGE_SIZE))
    frame.page=math.min(frame.page,pages)
    local offset=(frame.page-1)*PAGE_SIZE
    for index,button in ipairs(frame.rows) do
        local result=frame.results[offset+index]
        if result~=button.result then E.HideConfigTooltip(button)end
        button.result=result
        if result then
            local id,name,detail,icon,value
            if type(result)=='table' then
                id,name,detail,icon,value=result.id,result.name,result.detail,result.icon,result.value
            else
                id,value=result,result
                name,detail,icon=GetSpellInfo(id)
            end
            button.id=id
            button.value=value
            button.name:SetText(name or tostring(id))
            button.detail:SetText(detail or '')
            button.number:SetText(id and tostring(id) or '')
            button.art:SetTexture(icon or QUESTION)
            button:Show()
        else
            button.id,button.value=nil,nil
            button:Hide()
        end
    end
    frame.status:SetText(status or ('Page '..frame.page..' of '..pages))
    if frame.page>1 then frame.back:Enable() else frame.back:Disable() end
    if frame.page<pages then frame.next:Enable() else frame.next:Disable() end
end

local function lookup(frame, id, name)
    if #frame.results>=LIMIT or frame.seen[id] then return end
    name=name or GetSpellInfo(id)
    if not name or not name:lower():find(frame.query,1,true) then return end
    frame.seen[id]=true
    frame.results[#frame.results+1]=id
end

local function searchSpellbook(frame)
    if not GetNumSpellTabs or not GetSpellTabInfo or not GetSpellLink then return end
    for index=1,GetNumSpellTabs() do
        local _,_,offset,count=GetSpellTabInfo(index)
        if offset and count then
            for slot=offset+1,offset+count do
                local link=GetSpellLink(slot,BOOKTYPE_SPELL or 'spell')
                local id=link and tonumber(link:match('spell:(%d+)'))
                if id then lookup(frame,id) end
            end
        end
    end
end

local function finish(frame, message)
    frame:SetScript('OnUpdate',nil)
    frame.statusMessage=message
    repaint(frame,message)
end

local function start(frame)
    frame.pending=nil
    if frame.find then
        if frame.query=='' then finish(frame,frame.findPrompt or 'Type to search spells, macros and items');return end
        local results=frame.find(frame.query)
        for i=1,math.min(#results,LIMIT) do frame.results[i]=results[i] end
        finish(frame,#frame.results==0 and (frame.findEmpty or 'No matching actions') or nil)
        return
    end
    local id=tonumber(frame.query:match('^%d+$'))
    if id then
        if GetSpellInfo(id) then frame.results[1]=id end
        finish(frame,not frame.results[1] and 'Spell ID not found on this client' or nil)
        return
    end
    searchSpellbook(frame)
    if #frame.query<2 then
        finish(frame,'Type at least two letters to search spells')
        return
    end
    if not E.SpellSearchRanges then
        finish(frame,#frame.results==0 and 'No matching spellbook entries. You can also search by spell ID.' or nil)
        return
    end
    frame.ranges=E.SpellSearchRanges:gmatch('(%d+) (%d+)')
    frame.scanID=nil
end

local function advance(frame,elapsed)
    if frame.pending then
        frame.pending=frame.pending-elapsed
        if frame.pending>0 then return end
        start(frame)
        if not frame.ranges then return end
    end
    local before=#frame.results
    local clock=debugprofilestop
    local deadline=clock and clock()+1.5
    for index=1,BATCH do
        if #frame.results==LIMIT then
            frame.ranges=nil
            finish(frame,'96 matches. Type more of the spell name to narrow the list.')
            return
        end
        if not frame.scanID or frame.scanID>frame.rangeEnd then
            local first,last=frame.ranges()
            if not first then
                frame.ranges=nil
                finish(frame,#frame.results==0 and 'No matching client spells' or nil)
                return
            end
            frame.scanID,frame.rangeEnd=tonumber(first),tonumber(last)
        end
        lookup(frame,frame.scanID)
        frame.scanID=frame.scanID+1
        if deadline and index%32==0 and clock()>=deadline then break end
    end
    if #frame.results~=before or not frame.scanning then
        frame.scanning=true
        repaint(frame,'Searching client spells…')
    end
end

local function restart(frame)
    frame.query=(frame.input:GetText() or ''):lower():match('^%s*(.-)%s*$')
    frame.pending=.12
    frame.ranges=nil
    frame.scanning=nil
    frame.statusMessage=nil
    for index=#frame.results,1,-1 do frame.results[index]=nil end
    for id in pairs(frame.seen) do frame.seen[id]=nil end
    frame.page=1
    repaint(frame,'Searching…')
    frame:SetScript('OnUpdate',advance)
end

local function selectResult(frame,value)
    if not value or not frame.choose then return end
    local choose=frame.choose
    frame:Hide()
    choose(value)
end

local function build()
    local frame=CreateFrame('Frame','StormUISpellSearch',UIParent)
    frame.rows,frame.results,frame.seen={},{},{}
    frame:SetSize(WIDTH,HEIGHT)
    frame:SetFrameStrata('TOOLTIP')
    frame:SetFrameLevel(120)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    E.CPA.SetPanelAppearance(frame,'popup')
    frame:Hide()
    local label=U.Text(frame,'Find a spell by name or ID',10,-7,10,296)
    label:SetHeight(16)
    frame.title=label
    local close=CreateFrame('Button',nil,frame,'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT',frame,'TOPRIGHT',0,0)
    close:SetScript('OnClick',function()frame:Hide()end)
    frame.input=U.EditBox(frame,WIDTH-20,24)
    frame.input:SetPoint('TOPLEFT',frame,'TOPLEFT',10,-26)
    if frame.input.SetMaxLetters then frame.input:SetMaxLetters(80) end
    frame.input:SetScript('OnTextChanged',function()if frame:IsShown()then restart(frame)end end)
    frame.input:SetScript('OnEscapePressed',function()frame:Hide()end)
    frame.input:SetScript('OnEnterPressed',function()
        local row=frame.rows[1]
        selectResult(frame,row.value)
    end)
    for index=1,PAGE_SIZE do
        local row=CreateFrame('Button',nil,frame)
        local column=(index-1)%COLUMNS
        local line=math.floor((index-1)/COLUMNS)
        row:SetSize(CELL_WIDTH,34)
        row:SetPoint('TOPLEFT',frame,'TOPLEFT',10+column*(CELL_WIDTH+6),-55-line*38)
        row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
        row.art=row:CreateTexture(nil,'ARTWORK')
        row.art:SetSize(24,24)
        row.art:SetPoint('LEFT',row,'LEFT',3,0)
        row.art:SetTexCoord(.08,.92,.08,.92)
        row.name=U.Text(row,'',34,-3,10,184)
        row.name:SetHeight(16)
        row.detail=U.Text(row,'',34,-18,9,115)
        row.detail:SetHeight(14)
        row.detail:SetTextColor(.72,.76,.82,1)
        row.number=U.Text(row,'',151,-18,9,67)
        row.number:SetHeight(14)
        row.number:SetJustifyH('RIGHT')
        row:SetScript('OnClick',function(self)selectResult(frame,self.value)end)
        U.Tip(row,function(self)
            if self.value then return self.name:GetText(),self.id end
        end)
        frame.rows[index]=row
    end
    local function turn(offset)
        frame.page=math.max(1,math.min(math.ceil(#frame.results/PAGE_SIZE),frame.page+offset))
        repaint(frame,frame.ranges and 'Searching client spells…' or frame.statusMessage)
    end
    frame.status=U.Text(frame,'',10,-252,9,266)
    frame.status:SetHeight(20)
    frame.back=U.Button(frame,'<',U.ActionWidth,function()turn(-1)end)
    frame.next=U.Button(frame,'>',U.ActionWidth,function()turn(1)end)
    frame.back:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-48,6)
    frame.next:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-10,6)
    frame:EnableMouseWheel(true)
    frame:SetScript('OnMouseWheel',function(_,delta)turn(-delta)end)
    frame:SetScript('OnHide',function(self)
        if self.anchor and E.SetConfigPopupCatcher then E.SetConfigPopupCatcher()end
        self.input:ClearFocus()
        E.HideConfigTooltip(self)
        self:SetScript('OnUpdate',nil)
        self.choose,self.anchor,self.ranges,self.pending,self.find=nil,nil,nil,nil,nil
    end)
    E.CPA.RegisterEscapeWindow(frame)
    return frame
end

function E.HideSpellSearch()
    if popup then popup:Hide() end
end

function E.ShowSpellSearch(anchor,choose,options)
    popup=popup or build()
    if popup:IsShown()and popup.anchor==anchor then popup:Hide();return end
    if E.HideChoiceMenu then E.HideChoiceMenu() end
    popup:Hide()
    popup.anchor,popup.choose=anchor,choose
    popup.find=options and options.find
    popup.findPrompt,popup.findEmpty=options and options.prompt,options and options.empty
    popup.title:SetText(options and options.title or 'Find a spell by name or ID')
    if E.GetConfigScale then popup:SetScale(E.GetConfigScale()) end
    if E.PlaceConfigPopup then E.PlaceConfigPopup(popup,anchor,WIDTH,HEIGHT)
    else popup:ClearAllPoints();popup:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',0,-4)end
    popup.input:SetText('')
    popup:Show()
    if E.SetConfigPopupCatcher then E.SetConfigPopupCatcher(popup,E.HideSpellSearch)end
    restart(popup)
    popup.input:SetFocus()
end
end

-- Native, pooled priority-list editor shared by every configurable timer lane.
local E=EpochModsStormscion
local U=E and E.ResourceConfigUI
if not U then return end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local function button(parent,label,callback)
 local b=U.Button(parent,label,U.ActionWidth,callback);U.Font(b:GetFontString(),9);return b
end
local function tipIcon(item,l)
 if not item then return end
 local id=item.type=='spell'and item.id or(l.BuiltinTimers[item.source]and l.BuiltinTimers[item.source].id)
 return l.ItemName(item)..(id and('\nSpell ID: '..id)or'\nBuilt-in resource timer'),id
end
function E.BuildResourceSpellPicker(page,field)
 local row=CreateFrame('Frame',nil,page);row:SetWidth(340);row.field=field;row.module=field.module or'resources';row.rows={}
 page.controls[#page.controls+1]=row
 local key=field.laneKey
 local function lane()return field.listAPI and field.listAPI()or E.Resources.TimerLanes end
 local header=U.Text(row,field.listHeader or'Priority: first active wins',6,-2,10,170);header:SetHeight(18)
 U.Text(row,'Color',176,-3,8,30):SetHeight(16)
 U.Text(row,'Flash',207,-3,8,32):SetHeight(16)
 local function refresh()if field.listAPI then if page.refresh then page.refresh()end elseif E.RefreshResourceEditor then E.RefreshResourceEditor()elseif E.RefreshResourceDetails then E.RefreshResourceDetails()end end
 local function finish(ok,message,deferred)
  row.message=ok==false and message or nil
  if deferred and ok~=false then if E.CPA and E.CPA.RequestApply then E.CPA.RequestApply(row.module)else E.Resources.ApplySettings()end end
  refresh()
 end
 local function setColor(item,clear)
  local l=lane();local original=item.color and{item.color[1],item.color[2],item.color[3]}
  local function index()
   for i,current in ipairs(l.GetItems(key)or{})do if current.type==item.type and((item.type=='spell'and current.id==item.id)or(item.type=='timer'and current.source==item.source))then return i end end
  end
  local function apply(color)
   local i=index();if not i then return end
   local ok,msg=l.SetItemColor(key,i,color,true);finish(ok,msg,true)
  end
  if clear then apply(nil);return end
  local col=l.ItemColor(item)
  local initializing=true
  ColorPickerFrame:Hide();ColorPickerFrame.hasOpacity=false
  ColorPickerFrame.func=function()if initializing then return end;local r,g,b=ColorPickerFrame:GetColorRGB();apply({r,g,b})end
  ColorPickerFrame.opacityFunc=nil
  ColorPickerFrame.cancelFunc=function()apply(original)end
  ColorPickerFrame.previousValues={col[1],col[2],col[3]}
  ColorPickerFrame:SetColorRGB(col[1],col[2],col[3]);ColorPickerFrame:Show()
  if ColorPickerFrame.Raise then ColorPickerFrame:Raise()end
  initializing=false
 end
 local function make(i)
  local r=CreateFrame('Frame',nil,row);r:SetSize(328,26);row.rows[i]=r
  r.icon=CreateFrame('Button',nil,r);r.icon:SetSize(20,20);r.icon:SetPoint('TOPLEFT',r,'TOPLEFT',0,-3)
  r.art=r.icon:CreateTexture(nil,'ARTWORK');r.art:SetAllPoints(r.icon)
  r.name=U.Text(r,'',26,-5,9,114);r.name:SetHeight(20)
  if field.editItem then
   r.tag=U.IconButton(r,'Entry settings','settings',function()field.editItem(key,r.index)end,U.ActionWidth,U.ActionHeight)
  else
   r.tag=button(r,'',function()
    local tag
    if r.item.tag==nil then tag='hot'elseif r.item.tag=='hot'then tag='buff'elseif r.item.tag=='buff'then tag='debuff'end
    finish(lane().SetItemTag(key,r.index,tag))
   end)
  end
  r.tag:SetPoint('TOPLEFT',r,'TOPLEFT',144,-1);U.Tip(r.tag,field.editItem and(field.noFlash and'Entry visibility.'or'Entry visibility, sounds and emotes.')or'Color role: A = automatic, H = healing over time, B = buff, D = debuff. Click to change.')
  r.color=CreateFrame('Button',nil,r);r.color:SetSize(U.ActionWidth,U.ActionHeight);r.color:SetPoint('TOPLEFT',r,'TOPLEFT',176,-1)
  r.color:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1});r.color:SetBackdropColor(.06,.08,.1,1)
  r.swatch=r.color:CreateTexture(nil,'ARTWORK');r.swatch:SetTexture(WHITE);r.swatch:SetPoint('TOPLEFT',r.color,'TOPLEFT',3,-3);r.swatch:SetPoint('BOTTOMRIGHT',r.color,'BOTTOMRIGHT',-3,3)
  if r.color.RegisterForClicks then r.color:RegisterForClicks('LeftButtonUp','RightButtonUp')end
  r.color:SetScript('OnClick',function(_,mouse)setColor(r.item,mouse=='RightButton'or(IsShiftKeyDown and IsShiftKeyDown()))end)
  U.Tip(r.color,function()
   local tip='Choose a color override. Right-click or Shift-click to inherit the global palette again.'
   if not r.item or not E.ConfigValueText then return tip end
   local inherited={}
   for k,v in pairs(r.item)do if k~='color'then inherited[k]=v end end
   local color=E.ConfigValueText(lane().ItemColor(inherited))
   return color and (tip..'\n\nShared color · '..color)or tip
  end)
  r.flash=U.Check(r);r.flash:SetSize(18,18);r.flash:SetPoint('TOPLEFT',r,'TOPLEFT',209,-4)
  r.flash:SetScript('OnClick',function(self)finish(lane().SetItemFlash(key,r.index,not not self:GetChecked()))end)
  U.Tip(r.flash,field.listAPI and'Apply the selected tracker icon effect to this entry.'or'Flash this entry near expiry using the shared remaining-time threshold. Cast entries keep the original cast effects.')
  r.up=button(r,'^',function()finish(lane().MoveItem(key,r.index,-1))end);r.up:SetPoint('TOPLEFT',r,'TOPLEFT',234,-1)
  r.down=button(r,'v',function()finish(lane().MoveItem(key,r.index,1))end);r.down:SetPoint('TOPLEFT',r,'TOPLEFT',264,-1)
  r.remove=button(r,'x',function()finish(lane().RemoveItem(key,r.index))end);r.remove:SetPoint('TOPLEFT',r,'TOPLEFT',294,-1);r.remove:GetFontString():SetTextColor(1,.4,.35,1)
  U.Tip(r.up,'Move up in priority.');U.Tip(r.down,'Move down in priority.');U.Tip(r.remove,'Remove this spell or timer from this bar.')
  U.Tip(r.icon,function()return tipIcon(r.item,lane())end)
  return r
 end
 row.addID=U.EditBox(row,132,24)
 if row.addID.SetNumeric then row.addID:SetNumeric(true)end
 if row.addID.SetMaxLetters then row.addID:SetMaxLetters(10)end
 row.placeholder=U.Text(row,'Spell ID (Enter)',12,0,9,116);row.placeholder:SetHeight(18)
 local function add(id)
  local ok,msg=lane().AddSpell(key,id);if ok~=false then row.addID:SetText('')end;finish(ok,msg)
 end
 row.addID:SetScript('OnEnterPressed',function(self)add(self:GetText())end)
 row.addID:SetScript('OnTextChanged',function(self)if(self:GetText()or'')==''then row.placeholder:Show()else row.placeholder:Hide()end end)
 row.searchSpell=U.SpellSearchButton(row,function(self)
  if E.ShowSpellSearch then E.ShowSpellSearch(self,add)end
 end)
 if field.presetOptions and field.applyPreset then
  row.presets=U.Button(row,'Spec presets',88,function(self)
   E.ResourceChoiceMenu(self,field.presetOptions(),nil,function(option)finish(field.applyPreset(option))end)
  end)
  U.Tip(row.presets,'Add spells from a specialization preset to this list.')
 elseif not field.listAPI and lane().TimerChoices then
  local function timers(self,all)
   local l=lane()
   E.ResourceChoiceMenu(self,l.TimerChoices(l.IsReadout(key),all,true),nil,function(source)
    if source=='more'then timers(self,not all)else finish(l.AddTimer(key,source))end
   end)
  end
  row.presets=U.Button(row,'+ Timer',88,function(self)timers(self,false)end)
  U.Tip(row.presets,'Add a class timer to this priority list. Choose Show all for other classes.')
 end
 row.note=U.Text(row,'',6,0,9,328);row.note:SetHeight(30)
 row.refresh=function()
  local l=lane();local items,message=l.GetItems(key);items=items or{}
  for i,item in ipairs(items)do
   local r=row.rows[i]or make(i);r.index=i;r.item=item;r:ClearAllPoints();r:SetPoint('TOPLEFT',row,'TOPLEFT',6,-24-(i-1)*26)
   r.art:SetTexture(item.icon);if field.listAPI then r.art:SetAlpha(item.enabled==false and .35 or 1)end;r.name:SetText(l.ItemName(item));r.flash:SetChecked(l.ItemFlashEnabled(item))
   if field.noFlash or item.type=='timer'and(item.source==2 or item.source==9 or item.source==10 or item.source==11)then r.flash:Hide()else r.flash:Show();r.flash:Enable()end
   if field.editItem then r.tag:Show()
   elseif item.type=='spell'then r.tag:SetText(item.tag=='hot'and'H'or(item.tag=='debuff'and'D'or(item.tag=='buff'and'B'or'A')));r.tag:Show()else r.tag:Hide()end
   local col=l.ItemColor(item);r.swatch:SetVertexColor(col[1],col[2],col[3],1)
   r.color:SetBackdropBorderColor(item.color and .35 or .45,item.color and .9 or .55,item.color and 1 or .6,1)
   if i==1 then r.up:Disable()else r.up:Enable()end
   if i==#items then r.down:Disable()else r.down:Enable()end;r:Show()
  end
  for i=#items+1,#row.rows do row.rows[i]:Hide()end
  local y=-24-#items*26
  local casting=not field.listAPI and l.HasListCast and l.HasListCast(items)
  header:SetText(casting and #items==1 and 'Cast / channel' or field.listHeader or'Priority: first active wins')
  row.addID:ClearAllPoints();row.addID:SetPoint('TOPLEFT',row,'TOPLEFT',6,y)
  row.placeholder:ClearAllPoints();row.placeholder:SetPoint('TOPLEFT',row,'TOPLEFT',12,y-5)
  row.searchSpell:ClearAllPoints();row.searchSpell:SetPoint('TOPLEFT',row,'TOPLEFT',236,y)
  if row.presets then
   row.presets:ClearAllPoints();row.presets:SetPoint('TOPLEFT',row,'TOPLEFT',143,y)
   if not field.presetOptions or #field.presetOptions()>0 then row.presets:Show()else row.presets:Hide()end
  end
  if casting then row.addID:Hide();row.placeholder:Hide();row.searchSpell:Hide()
  else
   row.addID:Show();row.searchSpell:Show()
   if(row.addID:GetText()or'')==''then row.placeholder:Show()else row.placeholder:Hide()end
  end
  row.note:ClearAllPoints();row.note:SetPoint('TOPLEFT',row,'TOPLEFT',6,y-(casting and 0 or 29))
  local config=l.GetSettings()
  local help=casting and'Right-click the bar color to inherit. Add other timers with Add bar in the layout.'
   or config.flashEnabled==false and'Flashing is globally off. Right-click a color to inherit.'
   or'Right-click a color to inherit. Flash uses the shared expiry threshold.'
  row.note:SetText(row.message or message or field.help or help)
  row.note:SetTextColor(row.message and 1 or .7,row.message and .4 or .8,row.message and .3 or .85,1)
  row.layoutHeight=(casting and 54 or 88)+#items*26;row:SetHeight(row.layoutHeight)
 end
 row.refresh();return row
end

-- The spell editor uses each feature's existing rules and ordering.
do
local E=EpochModsStormscion
local T=E.PlayerAuras and E.PlayerAuras.Trackers
local U,W=E.ResourceConfigUI,E.ConfigWidgets
if not (T and T.List and U and W)then return end
local M={};E.SpellEffects=M
local trackerGroups={{'procs','Proc icon',1},{'missing','Missing buff reminder',1},
 {'priorityDebuffs','Missing target debuff',2},{'cooldowns','Cooldown icon'}}
local modes={{},{}};local sides={'left','right'}
local auraTypes={'Buff','Debuff'}
local white={1,1,1}
local function book()
 local entries,byID,byName,lanes={},{},{},{}
 local function entry(id)
  id=tonumber(id)
  if not id or id<=0 then return end
  if byID[id]then return byID[id]end
  local name,_,icon=GetSpellInfo(id)
  local row=name and byName[name]
  if not row then
   row={id=id,name=name or ('Spell '..id),icon=icon,tracker={},tints={},timers={{},{}}}
   entries[#entries+1]=row
   if name then byName[name]=row end
  end
  byID[id]=row
  return row
 end
 for _,definition in ipairs(trackerGroups)do
  local group,kind=definition[1],definition[3]
  for i,item in ipairs(T.List.GetItems(group))do
   local row=entry(item.id)
   if row then row.tracker[group]={index=i,item=item};row.used=true;if kind then row[kind]=true end end
  end
 end
 local S=E.ConditionalColors
 if S then
  local cfg=S.Settings()
  for _,key in ipairs(cfg.order)do
   local rule=cfg.rules[key]
   local row=rule and entry(rule.spell)
   if row then
    local kind=rule.filter==2 and 2 or 1
    row[kind]=true;row.used=true
    row.tints[#row.tints+1]={key=key,rule=rule,kind=kind}
   end
  end
 end
 local L=E.Resources and E.Resources.TimerLanes
 if L and L.GetLayout then
  local layout=L.GetLayout(true)
  for _,side in ipairs(sides)do
   for _,bar in ipairs(layout[side].items)do if bar.kind=='lane'then
    local key=bar.key
    local items=L.GetItems(key)
    if items and not L.HasListCast(items)then
     local location=layout.horizontal and (side=='left'and'Top'or'Bottom')or(side=='left'and'Left'or'Right')
     lanes[#lanes+1]={value=key,label=location..' / '..bar.label,enabled=bar.enabled}
     for i,item in ipairs(items)do
      local builtin=item.type=='timer'and L.BuiltinTimers[item.source]
      local row=entry(item.id or (builtin and builtin.id))
      if row then
       local tag=item.tag or (builtin and builtin.tag)
       local kind=tag=='debuff'and 2 or 1
       row[kind]=true;row.used=true;row.timers[kind][key]=i
      end
     end
    end
   end end
  end
 end
 local spec=T.RecommendationSpec()
 local preset=E.TrackerPreset and E.TrackerPreset(spec)
 for _,definition in ipairs(trackerGroups)do
  local group,kind=definition[1],definition[3]
  for _,item in ipairs(preset and preset[group]or{})do
   local row=entry(item.id)
   if row then row.suggested=true;if kind then row[kind]=true end end
  end
 end
 for _,item in ipairs(E.ClassResourceItems and E.ClassResourceItems(spec)or{})do
  local row=entry(item.id)
  if row then row.suggested=true;row[item.tag=='debuff'and 2 or 1]=true end
 end
 for _,row in ipairs(entries)do if not (row[1]or row[2])then row[1]=true end end
 table.sort(entries,function(a,b)
  if a.used~=b.used then return a.used==true end
  if a.name==b.name then return a.id<b.id end
  return a.name<b.name
 end)
 return entries,lanes,entry
end
local function inCombat()
 return InCombatLockdown and InCombatLockdown()
end
local function run(frame,method,...)
 local ok,message
 if inCombat()then ok,message=false,'Edit spell effects outside combat.'
 else ok,message=method(...)end
 frame.message=ok==false and message or nil
 frame.page.refresh()
end
local function trackerIcon(group,use,id,on)
 if not use then if on then return T.List.AddSpell(group,id)end;return end
 if on and use.item.enabled==false then
  local ok,message=T.List.SetAction(group,use.index,'enabled',true)
  if ok==false then return ok,message end
 end
 return T.List.SetAction(group,use.index,'showIcon',on)
end
local function usable(button,wanted)
 if wanted then button:Enable()else button:Disable()end
end
local function tint(frame,on)
 local S=E.ConditionalColors
 local rule=frame.tint and frame.tint.rule
 if rule then rule.enabled=on
 elseif on then
  local ok,key=S.AddRuleForSpell(frame.spell.id,frame.kind,frame.tintChoice or 1)
  if not ok then return ok,key end
  frame.state.tint=key
 end
 S.ApplySettings()
end
local function newTimer(frame)
 local L=E.Resources and E.Resources.TimerLanes
 if not L then return end
 local options={}
 for _,side in ipairs(sides)do
  for _,target in ipairs(L.AddTargets(side))do
   if target.count<target.max then
    options[#options+1]={value={side,target.key},label='New bar with '..target.label..' ('..side..')'}
   end
  end
 end
 if #options==0 then return run(frame,function()return false,'Enable a meter or free a timer bar slot in Resources.'end)end
 E.ResourceChoiceMenu(frame.timerNew,options,nil,function(destination)
  run(frame,function()
   local tag=frame.kind==2 and'debuff'or'buff'
   local ok,key=L.AddLane(destination[1],destination[2],8,{{type='spell',id=frame.spell.id,tag=tag}})
   if ok then frame.state.lane=key;return true end
   return ok,key
  end)
 end)
end
function M.Build(page,kind)
 local frame=CreateFrame('Frame',nil,page);frame:SetSize(340,260);frame.page=page;frame.kind=kind;frame.state=modes[kind]
 frame.controls={};frame.refresh=page.refresh
 local state=frame.state
 local function selectSpell(id)
  state.id=tonumber(id);state.lane=nil;state.tint=nil;frame.tintChoice=nil;frame.message=nil
  page.refresh()
 end
 local function selectRule(key)
  local rule=E.ConditionalColors.Settings().rules[key]
  if not rule then return end
  local filter=rule.filter==2 and 2 or 1
  if filter~=kind then return M.Open(filter,tonumber(rule.spell),nil,nil,key)end
  state.id,state.tint,state.showTint=tonumber(rule.spell),key,true
  page.refresh()
 end
 local function dropdown(parent,width,x,y,callback)
  local b=W.dropdown(parent,'',width,callback)
  b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  return b
 end
 local function button(parent,label,width,x,y,callback)
  local b=W.button(parent,label,width,callback)
  b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  return b
 end
 local function toggle(parent,label,y,callback)
  return W.checkbox(parent,label,y,false,callback)
 end
 frame.select=dropdown(frame,248,4,0,function(anchor)
  local options={}
  for _,row in ipairs(frame.entries)do
   options[#options+1]={value=row.id,label=row.name..(row.used and '' or ' (suggested)'),icon=row.icon}
  end
  E.ResourceChoiceMenu(anchor,options,frame.spell and frame.spell.id,selectSpell)
 end)
 frame.search=button(frame,'Find spell',82,256,0,function(anchor)
  if E.ShowSpellSearch then E.ShowSpellSearch(anchor,selectSpell)end
 end)
 local controls=CreateFrame('Frame',nil,frame);controls:SetSize(340,178)
 controls:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-29)
 frame.trackers={}
 local y=-2
 for _,definition in ipairs(trackerGroups)do
  local group,label,scope=definition[1],definition[2],definition[3]
  if not scope or scope==kind then
   local row={}
   row.check=toggle(controls,label,y,function(on)
    run(frame,trackerIcon,group,frame.spell.tracker[group],frame.spell.id,on)
   end)
   row.status=W.text(controls,'',191,y-4,9,84);row.status:SetTextColor(.7,.71,.74)
   row.options=button(controls,'Options',62,276,y+2,function()
    E.OpenTrackerActions(group,frame.spell.tracker[group].index)
   end)
   frame.trackers[group]=row;y=y-25
  end
 end
 frame.timer=toggle(controls,'Show on timer bar',y,function(on)
  local L=E.Resources.TimerLanes
  local key=state.lane
  local index=frame.spell.timers[kind][key]
  if on and not index then run(frame,L.AddSpell,key,frame.spell.id,kind==2 and'debuff'or nil)
  elseif not on and index then run(frame,L.RemoveItem,key,index)end
 end)
 W.tip(frame.timer,'Add this aura to the selected Resources timer bar.')
 frame.timerBar=dropdown(controls,139,139,y+2,function(anchor)
  E.ResourceChoiceMenu(anchor,frame.lanes,state.lane,function(key)state.lane=key;page.refresh()end)
 end)
 W.tip(frame.timerBar,function()return frame.timerBar:GetText()end)
 frame.timerNew=button(controls,'New',56,282,y+2,function()if not inCombat()then newTimer(frame)end end)
 W.tip(frame.timerNew,'Create a Resources timer bar for this spell.')
 y=y-27
 frame.tintCheck=toggle(controls,'Tint a bar',y,function(on)run(frame,tint,frame,on)end)
 W.tip(frame.tintCheck,'Apply this tint to the Player Frame and Resources when Colors is enabled.')
 frame.tintBar=dropdown(controls,125,139,y+2,function(anchor)
  local S=E.ConditionalColors;local options={}
  for i,label in ipairs(S.TintChoices)do options[i]={value=i,label=label}end
  E.ResourceChoiceMenu(anchor,options,frame.tintChoice,function(choice)
   run(frame,function()
    frame.tintChoice=choice
    if frame.tint then S.SetTintChoice(frame.tint.rule,choice);S.ApplySettings()end
   end)
  end)
 end)
 frame.tintColor=U.ColorSwatch(controls,30,24)
 frame.tintColor:SetPoint('TOPLEFT',controls,'TOPLEFT',268,y+2)
 frame.tintColor:SetScript('OnClick',function()
  local select=frame.tint
  if inCombat()or not select then return end
  local S=E.ConditionalColors
  U.OpenColor('conditionalColors',{key='spellTint',rgbOnly=true},function()page.refresh()end,{
   owner=frame.tintColor,get=function()return select.rule.color or white end,
   set=function(value)
    if not inCombat()and S.Settings().rules[select.key]==select.rule then select.rule.color=value;S.ApplySettings()end
   end,
  })
 end)
 W.tip(frame.tintColor,'Choose the aura tint shared by the Player Frame and Resources.')
 y=y-28
 frame.tintOptions=button(frame,'Tint options',108,230,0,function()
  state.showTint=not state.showTint
  page.refresh()
 end)
 W.tip(frame.tintOptions,'Edit tint strength, add colors for this spell, or choose which rule takes priority.')
 local order=dropdown(frame,216,4,0,function(anchor)
  local options={{value='',label='Hide priority lists'}}
  for _,definition in ipairs(trackerGroups)do
   local scope=definition[3]
   if (not scope or scope==kind)and T.ListFields[definition[1]]then options[#options+1]={value=definition[1],label=definition[2]}end
  end
  E.ResourceChoiceMenu(anchor,options,state.order,function(value)state.order=value~=''and value or nil;page.refresh()end)
 end)
 W.tip(order,'Reorder or remove tracker entries, set icon colors, and apply specialization presets.')
 local hint=W.text(frame,'',5,0,9,330);hint:SetHeight(26);hint:SetTextColor(.82,.72,.51)
 local queues={}
 local function makeTintPanel(use)
  local S=E.ConditionalColors
  local panel=CreateFrame('Frame',nil,frame);panel:SetSize(340,116);panel.controls={}
  panel.rules=dropdown(panel,334,4,0,function(anchor)
   local cfg=S.Settings()
   local options={}
   for index,key in ipairs(cfg.order)do
    local rule=cfg.rules[key]
    if rule then
     local spell=tonumber(rule.spell)
     local name,_,icon
     if spell then name,_,icon=GetSpellInfo(spell)end
     local bar=S.TintChoices[S.TintChoice(rule)]
     local label=index..'. '..(name or rule.spell~=''and rule.spell or'Unassigned')..' / '..bar..' ('..auraTypes[rule.filter==2 and 2 or 1]..')'
     options[#options+1]={value=key,label=label,icon=icon}
    end
   end
   E.ResourceChoiceMenu(anchor,options,frame.tint and frame.tint.key,selectRule)
  end)
  W.tip(panel.rules,'The first active rule for a bar wins. This list includes both buff and debuff tints.')
  panel.strength=U.Field(panel,'conditionalColors',{
   key='rules.'..use.key..'.strength',label='Tint strength (%)',type='range',min=0,max=100,step=1,default=100,
  })
  panel.strength:SetPoint('TOPLEFT',panel,'TOPLEFT',0,-27)
  panel.earlier=button(panel,'Earlier',75,4,-61,function()run(frame,S.MoveRule,frame.tint.key,-1)end)
  panel.later=button(panel,'Later',75,85,-61,function()run(frame,S.MoveRule,frame.tint.key,1)end)
  panel.add=button(panel,'Add tint',82,166,-61,function()
   run(frame,function()
    local ok,key=S.AddRuleForSpell(frame.spell.id,kind,frame.tintChoice or 1)
    if ok then state.tint=key;S.ApplySettings()end
    return ok,key
   end)
  end)
  panel.remove=button(panel,'Remove',84,254,-61,function()run(frame,S.RemoveRule,frame.tint.key)end)
  panel.spell=button(panel,'Change spell',108,4,-90,function(anchor)
   local picked=frame.tint
   E.ShowSpellSearch(anchor,function(id)
    run(frame,function()
     if S.Settings().rules[picked.key]~=picked.rule then return end
     picked.rule.spell=tostring(id)
     state.id=id
     S.ApplySettings()
    end)
   end)
  end)
  panel.filter=dropdown(panel,98,118,-90,function(anchor)
   local picked=frame.tint
   E.ResourceChoiceMenu(anchor,{{value=1,label='Buff'},{value=2,label='Debuff'}},kind,function(filter)
    if filter==kind then return end
    run(frame,function()
     if S.Settings().rules[picked.key]~=picked.rule then return end
     picked.rule.filter=filter
     S.ApplySettings()
     selectRule(picked.key)
    end)
   end)
  end)
  panel.preview=CreateFrame('Frame',nil,panel);panel.preview:SetSize(340,78)
  panel.preview:SetPoint('TOPLEFT',panel,'TOPLEFT',0,-118)
  return panel
 end
 local function refreshTintPanel()
  local S=E.ConditionalColors
  local cfg=S.Settings()
  local use=frame.tint
  local key=use and use.key or cfg.order[1]
  if not key then return 0 end
  local panel=frame.tintPanel or makeTintPanel({key=key});frame.tintPanel=panel
  local rule=use and use.rule
  local index=0
  for position,id in ipairs(cfg.order)do if key==id then index=position;break end end
  panel.rules:SetText(use and ('Tint priority '..index..' / '..#cfg.order)or 'Choose a tint rule')
  panel.strength.field.key='rules.'..key..'.strength'
  if rule then panel.strength:Show();panel.strength.refresh()else panel.strength:Hide()end
  usable(panel.earlier,rule and index>1);usable(panel.later,rule and index<#cfg.order)
  usable(panel.remove,rule);usable(panel.add,frame.spell and #cfg.order<S.maxRules)
  usable(panel.spell,rule and E.ShowSpellSearch);usable(panel.filter,rule)
  panel.filter:SetText(auraTypes[kind])
  local ui=E.PlayerFrame and E.PlayerFrame.PreviewUI
  local sample=rule and (rule.bar==1 or rule.bar==2) and ui and ui.RenderColors
  if sample then
   local weight=rule.enabled~=false and cfg.enabled~=false and S.Strength(rule,100)or 0
   sample(panel.preview,rule.bar,S.PowerType(rule.power),rule.color or white,weight)
   panel.preview:Show()
  else panel.preview:Hide()end
  return sample and 198 or 116
 end
 function frame.Refresh()
  local self=frame
  local entries,lanes,entry=book()
  local spell=state.id and entry(state.id)
  local list={}
  for _,row in ipairs(entries)do
   if row[kind] or row==spell then
    list[#list+1]=row
    if not state.id and state.lane and row.timers[kind][state.lane] and not spell then spell=row end
   end
  end
  local S=E.ConditionalColors
  local colors=S and S.Settings()
  local savedRule=state.tint and colors and colors.rules[state.tint]
  local unassigned=savedRule and not tonumber(savedRule.spell)
  if unassigned then spell=nil else spell=spell or list[1]end
  state.id=spell and spell.id
  local stateLane
  self.entries,self.spell,self.lanes=list,spell,lanes
  self.select:SetText(spell and spell.name or 'Choose a spell')
  usable(self.select,#list>0)
  self.tint=nil
  local bottom=spell and 29-y or 29
  if spell then
   controls:Show()
   local cfg=T.Settings()
   for group,row in pairs(self.trackers)do
    local use=spell.tracker[group]
    local set=use and use.item.enabled~=false and use.item.showIcon~=false
    local groupActive=T.GroupEnabled(cfg,group)
    local combined=group=='cooldowns' and T.CooldownPlacement(cfg)==2
    row.check:SetChecked(not not (set and not combined))
    row.status:SetText(combined and 'Uses proc list' or set and not groupActive and 'Tracker off' or '')
    usable(row.check,not combined)
    usable(row.options,use and not combined and E.OpenTrackerActions)
   end
   local firstUsed
   for _,lane in ipairs(lanes)do
    if lane.value==state.lane then stateLane=lane end
    if spell.timers[kind][lane.value]and not firstUsed then firstUsed=lane end
   end
   stateLane=stateLane or firstUsed or lanes[1]
   state.lane=stateLane and stateLane.value
   self.timer:SetChecked(stateLane and spell.timers[kind][state.lane]~=nil);usable(self.timer,stateLane)
   self.timerBar:SetText(stateLane and(stateLane.label..(stateLane.enabled and ''or' (off)'))or 'Choose a bar')
   usable(self.timerBar,#lanes>0);usable(self.timerNew,E.Resources and E.Resources.TimerLanes)
   for _,use in ipairs(spell.tints)do
    if use.kind==kind and (not self.tint or use.key==state.tint)then self.tint=use end
   end
   local rule=self.tint and self.tint.rule
   if rule then self.tintChoice=S.TintChoice(rule)end
   self.tintCheck:SetChecked(rule and rule.enabled~=false);usable(self.tintCheck,S)
   self.tintBar:SetText(S and S.TintChoices[self.tintChoice or 1]or 'Choose a bar');usable(self.tintBar,S)
   usable(self.tintColor,rule)
   self.tintColor.swatch:SetVertexColor(E.CPA.Color(rule and rule.color,white))
  else
   controls:Hide()
   if unassigned then self.tint={key=state.tint,rule=savedRule}end
  end
  hint:ClearAllPoints();hint:SetPoint('TOPLEFT',self,'TOPLEFT',5,-bottom)
  hint:SetText(self.message or'')
  if self.message then bottom=bottom+27 end
  order:ClearAllPoints();order:SetPoint('TOPLEFT',self,'TOPLEFT',4,-bottom)
  order:SetText(state.order and ('Priority / '..T.GroupLabel(state.order))or 'Tracker priorities')
  self.tintOptions:ClearAllPoints();self.tintOptions:SetPoint('TOPLEFT',self,'TOPLEFT',230,-bottom)
  local hasTints=colors and #colors.order>0
  self.tintOptions:SetText(state.showTint and hasTints and 'Hide tints'or'Tint options')
  usable(self.tintOptions,hasTints)
  bottom=bottom+30
  local tintHeight=state.showTint and S and refreshTintPanel()or 0
  if self.tintPanel then
   if tintHeight>0 then
    self.tintPanel:ClearAllPoints();self.tintPanel:SetPoint('TOPLEFT',self,'TOPLEFT',0,-bottom)
    self.tintPanel:SetHeight(tintHeight);self.tintPanel:Show();bottom=bottom+tintHeight+5
   else self.tintPanel:Hide()end
  end
  for key,queue in pairs(queues)do if key~=state.order then queue:Hide()end end
  local field=state.order and T.ListFields[state.order]
  if field then
   local queue=queues[state.order]
   if not queue then
    queue=E.BuildResourceSpellPicker(self,field);queues[state.order]=queue
   end
   queue:ClearAllPoints();queue:SetPoint('TOPLEFT',self,'TOPLEFT',0,-bottom)
   queue.refresh();queue:Show();bottom=bottom+queue:GetHeight()
  end
  self:SetHeight(bottom+4)
 end
 return frame
end
function M.Open(kind,id,lane,group,tint)
 kind=kind==2 and 2 or 1
 local state=modes[kind]
 state.id,state.lane,state.tint,state.order,state.showTint=id,lane,tint,group,tint~=nil
 E.OpenConfig()
 return E.SelectConfigSection('auraTrackers','tracker_spells_'..kind)
end
end

-- Explicit, bounded runtime tools. Offline regression suites stay outside WoW.
do
local E=EpochModsStormscion
local D={previews={},samples={},maxSamples=40};E.Diagnostics=D
local nextExpiry,tick,updating
local function clock()return GetTime()end
local function notify()
 if D.stopping then return end
 if D.Refresh then D.Refresh()end
 if E.RefreshModulePreviewControls then E.RefreshModulePreviewControls()end
end
local function syncClock()
 local wanted=not not(D.sampling or D.simulating or nextExpiry)
 if wanted==not not updating then return end
 updating=wanted
 if not D.driver then D.driver=CreateFrame('Frame')end
 D.driver:SetScript('OnUpdate',wanted and tick or nil)
end
local function syncPreviews()
 nextExpiry=nil
 for _,deadline in pairs(D.previews)do
  if type(deadline)=='number'and(not nextExpiry or deadline<nextExpiry)then nextExpiry=deadline end
 end
 syncClock()
end
tick=function(_,dt)
 local now=clock()
 if nextExpiry and now>=nextExpiry then
  for kind,deadline in pairs(D.previews)do if type(deadline)=='number'and now>=deadline then D.Preview(kind,false)end end
 end
 if D.sampling and now>=D.sampleEnd then D.StopSampling()
 elseif D.sampling and now>=D.nextSample then D.Sample('sample');D.nextSample=now+5 end
 if D.simulating and D.DrawSimulation then D.simElapsed=(D.simElapsed or 0)+dt;if D.simElapsed>=.03 then D.simElapsed=0;D.DrawSimulation(now)end end
end
function D.Preview(kind,value)
 if value and InCombatLockdown and InCombatLockdown()then return false,'Start previews outside combat.'end
 local object=kind=='resources'and E.Resources or kind=='nameplates'and E.Nameplates or kind=='playerframe'and E.PlayerFrame or kind=='auras'and E.PlayerAuras or kind=='healing'and E.NativeHealPrediction or kind=='alerts'and E.Alerts or kind=='cooldowns'and E.Cooldowns or kind=='combatText'and E.CombatTextLoader or kind=='displays'and E.TextDisplays or kind=='itemrack'and E.ItemRackIntegration
 if value then
  if not object or not object.Preview then return false,'Module unavailable.'end
  local ok,result,message=pcall(object.Preview,true)
  if not ok then return false,tostring(result)end
  if result==false then return false,message or'Enable the module to preview it.'end
  D.previews[kind]=(kind=='resources'or kind=='playerframe'or E.Setup and E.Setup.holdPreview)and true or clock()+(kind=='auras'and 5 or kind=='displays'and 7 or 10)
 else
  D.previews[kind]=nil
  if object then
   if kind=='auras'and object.StopPreview then object.StopPreview()
   elseif object.Preview then object.Preview(false)end
  end
 end
 syncPreviews()
 notify();return true
end
-- Discover load-on-demand packs only at sample time. Never enable profiling
-- or force a database to load just to measure it.
local function counters()
 local memory,cpu,count,largest,peak=0,0,0,nil,0
 local profiling=GetCVar and GetCVar('scriptProfile')=='1' and GetAddOnCPUUsage and UpdateAddOnCPUUsage
 if UpdateAddOnMemoryUsage then UpdateAddOnMemoryUsage()end
 if profiling then UpdateAddOnCPUUsage()end
 local function read(name)
  local used=GetAddOnMemoryUsage and GetAddOnMemoryUsage(name)
  if used and used>peak then largest,peak=name,used end
  memory=memory+(used or 0);count=count+1
  if profiling then cpu=cpu+(GetAddOnCPUUsage(name)or 0)end
 end
 if GetNumAddOns and GetAddOnInfo and IsAddOnLoaded then
  for i=1,GetNumAddOns()do
   local name=GetAddOnInfo(i)
   if name and (name=='EpochModsStormscion'or name:match('^StormUI'))and IsAddOnLoaded(i)then read(name)end
  end
 else
  read('EpochModsStormscion')
  if E.CombatText then read('StormUICombatText')end
  if E.CombatMeter then read('StormUICombatMeter')end
 end
 return GetAddOnMemoryUsage and memory or nil,profiling and cpu or nil,count,largest,peak
end
local function context()
 local raid=GetNumRaidMembers and GetNumRaidMembers()or 0
 local party=GetNumPartyMembers and GetNumPartyMembers()or 0
 local group=raid>0 and 'Raid '..raid or party>0 and 'Party '..(party+1)or 'Solo'
 if UnitAffectingCombat and UnitAffectingCombat('player')then return group..' combat'end
 if IsResting and IsResting()then return group..' resting'end
 return group
end
-- Attach the counters only while the player is taking a sample. No permanent
-- event subscribers, per-frame allocations or automatic CPU profiling.
local function count(key)
 local counts=D.counts
 if counts and counts[key] then counts[key]=counts[key]+1 end
end
local function resetCounts()
 D.counts={barDraw=0,barRead=0,loot=0,merged=0,
  resourceGeometry=0,resourceBands=0,resourceAuraScans=0,resourcePrediction=0,resourceTextWrites=0,resourceLayouts=0}
 D.casts={}
end
local function sampleDungeonCast(id)
 if type(id)~='number'or id<=0 or id~=math.floor(id)then return end
 for _,known in ipairs(D.casts)do if known==id then return end end
 if #D.casts<12 then D.casts[#D.casts+1]=id end
end
function D.Sample(label)
 if not D.sampling then return false,'Start sampling first.'end
 local row={time=clock()-D.started,label=label or'mark',context=context(),fps=GetFramerate and GetFramerate()}
 row.memoryKB,row.cpuMS,row.loaded,row.largest,row.peakKB=counters()
 local prev=D.samples[#D.samples]
 if prev and row.cpuMS and prev.cpuMS and row.cpuMS>=prev.cpuMS and row.time>prev.time and row.loaded==prev.loaded then
  row.rate=(row.cpuMS-prev.cpuMS)/(row.time-prev.time)
 end
 if #D.samples>=D.maxSamples then table.remove(D.samples,1)end
 D.samples[#D.samples+1]=row;notify();return row
end
function D.StartSampling()
 if D.sampling then return true end
 resetCounts();E.CountSample=count;E.SampleDungeonCast=sampleDungeonCast
 D.samples={};D.started=clock();D.sampling=true;D.sampleEnd=D.started+180;D.nextSample=D.started+5
 D.Sample('start');syncClock();notify();return true
end
function D.StopSampling()
 if D.sampling then E.CountSample=nil;E.SampleDungeonCast=nil;D.Sample('stop');D.sampling=false end
 syncClock()
 notify()
end
function D.ClearReport()
 D.samples={};D.counts=nil;D.casts=nil
 if D.sampling then resetCounts()end
 notify()
end
function D.SetSimulation(value)
 D.simulating=not not value
 if D.simulating then D.simStarted=clock()elseif D.DrawSimulation then D.DrawSimulation()end
 syncClock()
 notify()
end
function D.StopAll()
 if D.stopping then return end
 D.stopping=true
 D.StopSampling();D.simulating=false
 local trackedPlayer,trackedAuras,trackedHealing,trackedAlerts,trackedCooldowns=
  D.previews.playerframe,D.previews.auras,D.previews.healing,D.previews.alerts,D.previews.cooldowns
 for kind in pairs(D.previews)do D.Preview(kind,false)end
 -- Also stop runtime previews started from a module's own preview shortcut.
 if E.Resources then
  local R=E.Resources
  if R.LaneAPI and R.LaneAPI.Preview and R.LaneAPI.Preview()then R.Preview(false);R.SetUnlocked(false)end
 end
 if E.Nameplates and E.Nameplates.preview then E.Nameplates.Preview(false)end
 if not trackedAuras and E.PlayerAuras and E.PlayerAuras.StopPreview then E.PlayerAuras.StopPreview()end
 if not trackedHealing and E.NativeHealPrediction then E.NativeHealPrediction.Preview(false)end
 if not trackedPlayer and E.PlayerFrame and E.PlayerFrame.StopPreview then E.PlayerFrame.StopPreview()end
 if not trackedAlerts and E.Alerts then E.Alerts.Preview(false)end
 if not trackedCooldowns and E.Cooldowns then E.Cooldowns.Preview(false)end
 if E.TextDisplays then E.TextDisplays.StopPreview()end
 if E.CombatText then
  if E.CombatText.unlocked then E.CombatText.SetUnlocked(false)
  elseif E.CombatText.preview then E.CombatText.Preview(false)end
 end
 syncClock()
 if D.DrawSimulation then D.DrawSimulation()end
 D.stopping=nil
 notify()
end
function D.Report()
 local lines={'Storm UI '..tostring(E.version),'Samples: '..#D.samples..(D.sampling and' (collecting)'or' (stopped)')}
 local client=E.Client
 if client and client.capabilities then
  local caps=client.capabilities
  lines[#lines+1]=string.format('Client %s (%s)   ·   Spell lookup %s   ·   Addon metadata %s',
   client.kind or 'unknown',client.interface or '?',caps.GetSpellInfo or 'unavailable',caps.GetAddOnMetadata or 'unavailable')
  lines[#lines+1]=string.format('Bag slots %s   ·   Bag items %s   ·   Item info %s',
   caps.GetContainerNumSlots or 'unavailable',caps.GetContainerItem or 'unavailable',caps.GetItemInfo or 'unavailable')
 end
 local last=D.samples[#D.samples]
 if D.counts then
  local c=D.counts
  lines[#lines+1]=string.format('StormBar  %d draws  ·  %d reads     Loot  %d events  ·  %d merged',c.barDraw,c.barRead,c.loot,c.merged)
  lines[#lines+1]=string.format('Resources  %d geometry rebuilds  ·  %d changed bands  ·  %d aura scans  ·  %d prediction queries  ·  %d text writes  ·  %d layout passes',
   c.resourceGeometry,c.resourceBands,c.resourceAuraScans,c.resourcePrediction,c.resourceTextWrites,c.resourceLayouts)
  if #D.casts>0 then lines[#lines+1]='Zul’Farrak · Other hostile casts  '..table.concat(D.casts,', ')end
 end
 local fps={}
 local lowest,peak
 for _,row in ipairs(D.samples)do
  if row.fps then fps[#fps+1]=row.fps end
  if row.fps and (not lowest or row.fps<lowest.fps)then lowest=row end
  if row.rate and (not peak or row.rate>peak.rate)then peak=row end
 end
 if #fps>0 then
  table.sort(fps)
  local median=(fps[math.ceil(#fps/2)]+fps[math.floor(#fps/2)+1])/2
  local first=D.samples[1]
  local delta=last.memoryKB and first.memoryKB and string.format('  ·  Memory change %+.2f MiB',(last.memoryKB-first.memoryKB)/1024)or''
  lines[#lines+1]=string.format('Median sampled FPS %.1f%s',median,delta)
 end
 if lowest then
  lines[#lines+1]=string.format('Lowest sampled FPS %.0f at %.0fs (%s)',lowest.fps,lowest.time,lowest.context)
 end
 if peak then
  lines[#lines+1]=string.format('Peak interval CPU %.1f ms/s at %.0fs (%s)',peak.rate,peak.time,peak.context)
 end
 if last and last.largest then
  lines[#lines+1]=string.format('%d loaded  ·  Largest %s (%.1f MiB)',last.loaded,last.largest,last.peakKB/1024)
 end
 for i=#D.samples,1,-1 do
  local row=D.samples[i]
  lines[#lines+1]=string.format('%.0fs  %s  %s%s%s%s',row.time,row.label,row.context,
   row.fps and string.format('  %.0f FPS',row.fps)or'',
   row.memoryKB and string.format('  %.1f MiB',row.memoryKB/1024)or'',
   row.rate and string.format('  CPU %.1f ms/s',row.rate)or'')
 end
 return table.concat(lines,'\n')
end
end

-- Compact General controls. Account font/window/minimap preferences stay global.
do
local E=EpochModsStormscion;local P,W=E.Profiles,E.ConfigWidgets
if not P or not W then return end
local confirm
local function status(ok,message)
 if message then E.Print(message)end
 E.RefreshProfileControls()
 return ok
end
local function cancelConfirm()
 if confirm then confirm.request=nil;confirm:Hide()end
end
local function confirmation(kind,name)
 if not confirm then
  local f=CreateFrame('Frame','StormUIProfileConfirm',UIParent);confirm=f;E.profileConfirm=f
  f:SetSize(420,158);f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetFrameStrata('FULLSCREEN_DIALOG');f:EnableMouse(true);f:SetClampedToScreen(true)
  if E.CPA and E.CPA.SetPanelAppearance then E.CPA.SetPanelAppearance(f,'popup')
  else E.UIControls.StyleField(f)end
  f.title=W.heading(f,'',nil,20,-16,14);f.title:SetWidth(380)
  f.message=W.text(f,'',20,-45,12,380);f.message:SetHeight(62)
  f.yes=W.button(f,'Yes',nil,function()
   local request=f.request;cancelConfirm();if not request then return end
   local active,shared,who=P.Info()
   if active~=request.active or shared~=request.shared or who~=request.who then return status(false,'Profile changed. Select the operation again.')end
   if request.kind=='delete'then
    if P.CanDelete then local ok,message=P.CanDelete(request.name);if not ok then return status(ok,message)end end
    status(P.Delete(request.name))
   elseif request.kind=='restore'then status(P.RestoreResetBackup(request.index))
   elseif request.kind=='custom'then status(P.RestoreCustom(request.index))
   else status(P.Reset())end
  end);f.yes:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',90,18)
  f.no=W.button(f,'No',nil,cancelConfirm);f.no:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-90,18)
  f:SetScript('OnHide',function()f.request=nil end)
  UISpecialFrames=UISpecialFrames or{};UISpecialFrames[#UISpecialFrames+1]='StormUIProfileConfirm'
 end
 local active,shared,who=P.Info()
 if kind=='delete'and P.CanDelete then local ok,message=P.CanDelete(name);if not ok then return status(ok,message)end end
 confirm.request={kind=kind,name=name or active,active=active,shared=shared,who=who,index=(kind=='restore'or kind=='custom')and name.value or nil}
 if kind=='delete'then
  confirm.title:SetText('Delete unused profile?')
  confirm.message:SetText('Delete "'..name..'"? This profile is unused. This cannot be undone.')
 elseif kind=='custom'then
  confirm.title:SetText('Restore last saved setup?')
  confirm.message:SetText('Restore the settings saved on '..name.label..' into "'..tostring(active)..'"? Use Undo to return to your current settings.')
 elseif kind=='restore'then
  confirm.title:SetText('Restore setup backup?')
  confirm.message:SetText('Restore '..name.label..' into "'..tostring(active)..'"? This replaces the active profile settings.')
 else
  confirm.title:SetText('Reset setup?')
  confirm.message:SetText('Save a timestamped backup of "'..tostring(active)..'", then reset its settings and reopen setup?')
 end
 confirm:SetScale(E.GetConfigScale());confirm:Show()
end
local function choose(anchor,mode)
 local options={};for _,name in ipairs(P.List())do if mode~='delete'or not P.CanDelete or P.CanDelete(name)then options[#options+1]={value=name,label=name}end end
 E.ResourceChoiceMenu(anchor,options,mode=='select'and P.Info()or nil,function(name)
  if mode=='delete'then confirmation('delete',name)else status((mode=='copy'and P.CopyFrom or P.Select)(name))end
 end)
end
local function recover(anchor)
 if P.draft then return end
 local backups=P.ResetBackups()
 local options={{value='reset',label='Reset setup…'}}
 if #backups>0 then
  options[#options+1]={heading=true,label='Restore a setup backup'}
  for _,backup in ipairs(backups)do options[#options+1]={value=backup,label=backup.label}end
 end
 E.ResourceChoiceMenu(anchor,options,nil,function(value)
  if P.draft then return end
  if value=='reset'then confirmation('reset')else confirmation('restore',value)end
 end)
end
function E.BuildProfileControls(page)
 page.profileSearchGroup=page.searchCapture
 if page.searchCapture then page.searchCapture.searchText='Last saved Custom checkpoint reset setup restore backup undo' end
 local function label(caption,y)
  local text=W.text(page,caption,8,y,11,100)
  text:SetHeight(24);text:SetJustifyV('MIDDLE')
 end
 label('Active profile',-8)
 page.profile=W.dropdown(page,'',340,function(self)choose(self,'select')end);page.profile:SetPoint('TOPLEFT',page,'TOPLEFT',112,-8)
 page.sharedProfile=W.checkbox(page,'Use shared profile',-12,false,function(value)status(P.UseShared(value))end)
 page.sharedProfile:ClearAllPoints();page.sharedProfile:SetPoint('TOPLEFT',page,'TOPLEFT',468,-12)
 page.sharedProfile.label:ClearAllPoints();page.sharedProfile.label:SetPoint('TOPLEFT',page,'TOPLEFT',490,-12)
 page.sharedProfile.label:SetSize(212,16);page.sharedProfile.label:SetJustifyV('MIDDLE')
 label('Profile name',-40)
 local edit=W.editBox(page,192,24);page.profileName=edit;edit:SetPoint('TOPLEFT',page,'TOPLEFT',112,-40)
 local function nameAction(operation)
  if P.draft then return end
  if status(operation(edit:GetText()))then edit:SetText('');edit:ClearFocus()end
 end
 edit:SetScript('OnEnterPressed',function()
  nameAction(P.New)
 end)
 edit:SetScript('OnEscapePressed',function(self)self:SetText('');self:ClearFocus()end)
 local function action(key,label,width,x,y,fn,choice)local b=(choice and W.dropdown or W.button)(page,label,width,fn);b:SetPoint('TOPLEFT',page,'TOPLEFT',x,y);page[key]=b;return b end
 action('newProfile','New',72,314,-40,function()nameAction(P.New)end)
 action('renameProfile','Rename',80,394,-40,function()nameAction(P.Rename)end)
 action('copyProfile','Copy from…',110,482,-40,function(self)choose(self,'copy')end,true)
 action('deleteProfile','Delete…',96,600,-40,function(self)choose(self,'delete')end,true)
 action('setup','Open setup',112,8,-78,function()E.OpenSetup()end)
 action('saveSetup','Save setup',104,128,-78,function()status(P.SaveCustom())end)
 action('customSetup','Restore saved setup',144,240,-78,function()
  local stamp,revision=P.LastCustom()
  if revision and not P.draft then confirmation('custom',{label=stamp,value=revision})end
 end)
 action('recovery','Setup recovery',132,392,-78,recover,true)
 action('undoProfile','Undo',72,532,-78,function()status(P.Undo())end)
 action('shareLayout','Share layout',92,612,-78,function()
  if P.draft then return end
  if E.OpenLayoutSharing then E.OpenLayoutSharing()
  else E.Print('Layout sharing is unavailable.')end
 end)
 page.profileStatus=W.text(page,'',8,-108,11,508);page.profileStatus:SetHeight(18)
 action('recentVisual','Recent visual changes',174,530,-106,function()E.SessionReview.Open('visual')end)
 W.tip(page.recentVisual,'Review this session’s bar appearance and frame size changes. Revert the latest unchanged value.')
 W.tip(edit,'Enter a profile name to create or rename it. Press Enter to create a new profile from the current module settings.')
 W.tip(page.profile,'Selects the active module profile for this character or its shared assignment. Font, minimap button and configuration-window preferences remain account-wide.')
 W.tip(page.sharedProfile,'Uses the shared module profile when checked. Uncheck to use the character profile. Account font and configuration preferences are always shared.')
 W.tip(page.copyProfile,'Choose another profile to copy over this one. Undo restores the previous module settings.')
 W.tip(page.deleteProfile,'Choose an unused profile, then confirm Yes or No. Active, assigned and Undo-retained profiles cannot be deleted.')
 W.tip(page.setup,'Open setup for this profile. Finish saves the draft. Cancel discards changes made in setup.')
 W.tip(page.recovery,'Reset setup with a timestamped backup, or restore a backup from an earlier reset.')
 W.tip(page.saveSetup,'Save the current profile settings to this character’s Custom setup checkpoint.')
 W.tip(page.customSetup,'Restore this character’s last saved Custom setup. Storm UI also saves edits when you close settings or lock a layout.')
 W.tip(page.undoProfile,'Restores the module profile state saved before the most recent profile operation.')
 W.tip(page.shareLayout,'Copy or import a layout code.')
end
function E.RefreshProfileControls()
 local f=E.configWindow;local page=f and f.pages[1];if not page or not page.profile then return end
 local name,shared=P.Info()
 page.profile:SetText(name or'Loading…')
 local checked=shared
 if P.pending and P.pending[1]=='shared'then checked=P.pending[2]end
 page.sharedProfile:SetChecked(checked)
 local drafting=not not P.draft
 local stamp=P.LastCustom()
 page.profileStatus:SetText(drafting and'Finish or cancel setup to manage profiles.'
  or P.pending and'Profile change queued until combat ends.'
  or stamp and ('Setup last saved '..stamp) or 'No saved setup for this character.')
 for _,key in ipairs({'profile','sharedProfile','newProfile','renameProfile','copyProfile','deleteProfile','recovery','shareLayout'})do
  if drafting then page[key]:Disable()else page[key]:Enable()end
 end
 page.profileName:EnableMouse(not drafting);page.profileName:SetAlpha(drafting and .55 or 1)
 if drafting then page.profileName:ClearFocus()end
 page.setup:SetText(drafting and'Back to setup'or'Open setup')
 if name and not drafting and not P.pending then page.saveSetup:Enable()else page.saveSetup:Disable()end
 if not drafting and P.CanUndo()then page.undoProfile:Enable()else page.undoProfile:Disable()end
 if not drafting and stamp then page.customSetup:Enable()else page.customSetup:Disable()end
 if page.generalSamples and E.RefreshGeneralSample then E.RefreshGeneralSample(page,'Profiles')end
end
E.OnProfileApplied=function()
 local f=E.configWindow;if not f then return end
 if f.RefreshSidebar then f.RefreshSidebar(f.selectedTab)end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 for _,page in ipairs(f.pages)do if page.built and page.refresh then page.refresh()end end
 E.RefreshConfigFooter()
end
E.BeforeProfileChange=function()
 cancelConfirm()
 if ColorPickerFrame then
  ColorPickerFrame.func=nil;ColorPickerFrame.opacityFunc=nil;ColorPickerFrame.cancelFunc=nil
  ColorPickerFrame:Hide()
 end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
end
local open=E.OpenConfig
E.OpenConfig=function(...)
 open(...);P.BeginCustomEdit();E.RefreshProfileControls()
 local f=E.configWindow
 if not f.stormProfileHooks then
  local previous=f:GetScript('OnHide')
  f:SetScript('OnHide',function(...)P.EndCustomEdit();cancelConfirm();if E.HideChoiceMenu then E.HideChoiceMenu()end;if previous then previous(...)end end)
  f.stormProfileHooks=true
 end
end
end

-- Lazy native UI and isolated resource simulator; never alters live unit APIs.
do
local E=EpochModsStormscion;local D,W=E.Diagnostics,E.ConfigWidgets
if not D or not W then return end
local window
local function output(ok,message)if not ok and message then E.Print(message)end end
local function build()
 local f=CreateFrame('Frame','StormUIDiagnostics',UIParent);window=f;D.window=f
 f:SetSize(580,610);f:SetScale(E.GetConfigScale());f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
 f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',function(self)self:StartMoving()end);f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 E.CPA.SetPanelAppearance(f,'window')
 W.text(f,'Storm UI - Diagnostics',14,-14,15,530)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-3,-3);close:SetScript('OnClick',function()f:Hide()end)
 f.note=W.text(f,'Tools are off by default. Closing this window stops all tools.',14,-42,10,550)
 f.checks={}
 for i,item in ipairs({{'resources','Resources preview'},{'nameplates','Nameplate preview'},{'auras','Player aura preview'},{'healing','Healing preview'},{'playerframe','Unit Frames preview'}})do
  local kind,label=item[1],item[2];local x=14+(i-1)%3*190;local y=-66-math.floor((i-1)/3)*29
  local b=W.checkbox(f,label,y,false,function(value)output(D.Preview(kind,value))end,true)
  b:ClearAllPoints();b:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);b.label:ClearAllPoints();b.label:SetPoint('TOPLEFT',f,'TOPLEFT',x+24,y-5);b.label:SetWidth(155);f.checks[kind]=b
 end
 f.sampling=W.checkbox(f,'Sample FPS, memory and CPU every 5 seconds for 3 minutes',-128,false,function(value)if value then D.StartSampling()else D.StopSampling()end end,true);f.sampling.label:SetWidth(520)
 local sample=W.button(f,'Mark sample',nil,function()output(D.Sample('mark'))end);sample:SetPoint('TOPLEFT',f,'TOPLEFT',14,-162)
 local stop=W.button(f,'Stop all',nil,D.StopAll);stop:SetPoint('LEFT',sample,'RIGHT',8,0)
 local clear=W.button(f,'Clear report',nil,D.ClearReport);clear:SetPoint('LEFT',stop,'RIGHT',8,0)
 local scroll=CreateFrame('ScrollFrame',nil,f);f.reportScroll=scroll;scroll:SetSize(536,108);scroll:SetPoint('TOPLEFT',f,'TOPLEFT',18,-198)
 local report=W.editBox(scroll,536,108);f.report=report;report:SetMultiLine(true);scroll:SetScrollChild(report)
 report:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 scroll:EnableMouseWheel(true);scroll:SetScript('OnMouseWheel',function(_,delta)f.reportOffset=math.max(0,math.min(math.max(0,report:GetHeight()-108),(f.reportOffset or 0)-delta*26));scroll:SetVerticalScroll(f.reportOffset)end)
 W.text(f,'FPS is client-wide. CPU needs profiling. Use /sui sample with this window closed.',14,-311,10,550)
 W.text(f,'Isolated resource simulator',14,-337,12,550)
 f.animate=W.checkbox(f,'Animate simulated resources',-360,false,D.SetSimulation,true);f.animate.label:SetWidth(260)
 local kinds={'mana','energy','rage'};local labels={'Caster / mana','Cat / energy','Bear / rage'};local colors={{.2,.55,1},{1,.8,.1},{1,.15,.15}}
 D.simValue=D.simValue or{.62,.55,.3};D.form=D.form or 1
 local form=W.button(f,labels[D.form],170,function(self)D.form=D.form%3+1;self:SetText(labels[D.form]);f.slider:SetValue(D.simValue[D.form]*100);D.DrawSimulation()end)
 form:SetPoint('TOPLEFT',f,'TOPLEFT',14,-394)
 f.slider=CreateFrame('Slider',nil,f);f.slider:SetSize(340,20);f.slider:SetPoint('TOPLEFT',f,'TOPLEFT',210,-395);f.slider:SetOrientation('HORIZONTAL')
 f.slider:SetMinMaxValues(0,100);f.slider:SetValueStep(1);W.sliderThumb(f.slider,10,20)
 f.slider:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8'});f.slider:SetBackdropColor(.12,.16,.2,1)
 f.pills={};f.readouts={}
 for k in ipairs(kinds)do
  local x=90+(k-1)*190;W.text(f,labels[k],x-65,-428,11,160);f.pills[k]={}
  for i=1,20 do
   local holder=CreateFrame('Frame',nil,f);holder:SetSize(20,6);holder:SetPoint('CENTER',f,'TOPLEFT',x+math.sin(math.pi*(i-1)/19)*8,-576+(i-1)*6.5)
   local bg=holder:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(holder);bg:SetTexture('Interface\\AddOns\\EpochModsStormscion\\Media\\Shield\\Textures\\Scaled\\SegmentRounded16.tga');bg:SetVertexColor(.08,.12,.14,1)
   local fill=holder:CreateTexture(nil,'ARTWORK');fill:SetTexture(bg:GetTexture());fill:SetPoint('LEFT',holder,'LEFT',0,0);fill:SetHeight(6)
   f.pills[k][i]=fill
  end
  f.readouts[k]=W.text(f,'',x-55,-588,11,130)
 end
 D.DrawSimulation=function(now)
  for k,list in ipairs(f.pills)do
   local value=D.simulating and now and(.5+.45*math.sin((now-(D.simStarted or now))*.9+k))or D.simValue[k]
   local color=colors[k];local alpha=k==D.form and 1 or .45
   for i,t in ipairs(list)do local fill=math.max(0,math.min(1,value*20-(i-1)))
    t:SetWidth(math.max(.001,20*fill));t:SetTexCoord(0,fill,0,1);t:SetVertexColor(color[1],color[2],color[3],alpha)
    if fill>0 then t:Show()else t:Hide()end
   end
   local text=k==1 and string.format('%.1fk',value*5)or tostring(math.floor(value*100+.5));if f.readouts[k]:GetText()~=text then f.readouts[k]:SetText(text)end
  end
 end
 f.slider:SetScript('OnValueChanged',function(_,value)D.simValue[D.form]=math.max(0,math.min(1,value/100));D.DrawSimulation()end);f.slider:SetValue(D.simValue[D.form]*100)
 D.Refresh=function()
  for kind,b in pairs(f.checks)do b:SetChecked(D.previews[kind]~=nil)end
  f.sampling:SetChecked(D.sampling==true);f.animate:SetChecked(D.simulating==true)
  local content=D.Report()
  local _,breaks=content:gsub('\n','')
  report:SetText(content)
  report:SetHeight(math.max(108,(breaks+1)*math.max(14,(select(2,report:GetFont())or 11)+3)+12))
  f.reportOffset=math.min(f.reportOffset or 0,report:GetHeight()-108)
  scroll:SetVerticalScroll(f.reportOffset)
 end
 f:SetScript('OnHide',function(self)report:ClearFocus();self:StopMovingOrSizing();D.StopAll()end)
 f:SetScript('OnShow',function()f:SetScale(E.GetConfigScale());D.Refresh()end)
 E.CPA.RegisterEscapeWindow(f)
 D.DrawSimulation();D.Refresh();return f
end
function E.OpenDiagnostics()local f=window or build();f:Show();return f end
end

-- Transient display history. Never part of SavedVariables or layout codes.
do
local E=EpochModsStormscion
local R={visual={},loot={}}
E.SessionReview=R
local window,context
local function insert(list,entry,limit)
 if #list>=limit then table.remove(list,1)end
 table.insert(list,entry)
 if window and window:IsShown()and window.list==list then window:render()end
end
local function profile()
 local id=E.Profiles and E.Profiles.LayoutContext()
 if id~=context then wipe(R.visual);context=id end
 return id
end
function R.Edit(key,label,before,after,read,write,gesture)
 if R.reverting or before==nil or before==after then return end
 local id=profile()
 if not id or not E.Profiles.LayoutEditStatus(id)then return end
 local last=R.visual[#R.visual]
 if gesture and last and last.gesture==gesture and last.key==key and last.after==before then
  before=last.before;table.remove(R.visual)
  if before==after then
   if window and window:IsShown()and window.list==R.visual then window:render()end
   return
  end
 end
 insert(R.visual,{key=key,label=label,before=before,after=after,read=read,write=write,gesture=gesture},10)
end
function R.Revert(entry)
 local id=profile()
 if not id or not entry or R.visual[#R.visual]~=entry then return false,'Choose the latest change for this profile.'end
 local ok,why=E.Profiles.LayoutEditStatus(id)
 if not ok then return false,why end
 if entry.read()~=entry.after then return false,'This setting has changed since the edit.'end
 R.reverting=true
 local applied=pcall(entry.write,entry.before)
 R.reverting=nil
 if not applied or entry.read()~=entry.before then return false,'Could not restore this setting.'end
 table.remove(R.visual)
 return true
end
function R.Loot(label,icon,count,link)
 insert(R.loot,{label=label,icon=icon,count=count,link=link,time=GetTime()},30)
end
function R.ClearLoot()
 wipe(R.loot)
 if window and window.list==R.loot then window:Hide()end
end
local function build()
 local W=E.ConfigWidgets
 local f=CreateFrame('Frame',nil,UIParent)
 f:Hide();f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetSize(444,308);f:SetPoint('CENTER')
 f:EnableMouse(true);f:EnableMouseWheel(true);f:SetMovable(true);f:SetClampedToScreen(true)
 f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',f.StartMoving);f:SetScript('OnDragStop',f.StopMovingOrSizing)
 E.CPA.SetPanelAppearance(f,'window');E.CPA.RegisterEscapeWindow(f)
 CreateFrame('Button',nil,f,'UIPanelCloseButton'):SetPoint('TOPRIGHT',-4,-4)
 local title=W.text(f,'',15,-14,14,380)
 local note=W.text(f,'',15,-244,10,414)
 note:SetHeight(30)
 local rows={}
 for i=1,8 do
  local row=CreateFrame('Button',nil,f);rows[i]=row
  row:SetPoint('TOPLEFT',14,-40-25*(i-1));row:SetSize(416,24)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
  row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetSize(19,19);row.icon:SetPoint('LEFT')
  row.text=W.text(row,'',0,-5,11,296);row.text:SetWordWrap(false)
  row.value=W.text(row,'',300,-5,11,114);row.value:SetJustifyH('RIGHT');row.value:SetWordWrap(false)
  row:SetScript('OnEnter',function(self)
   local e=self.entry;if not e then return end
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
   if e.link then GameTooltip:SetHyperlink(e.link)
   else GameTooltip:SetText(e.label);GameTooltip:AddLine(self.value:GetText(),1,1,1)end
   GameTooltip:Show()
  end)
  row:SetScript('OnLeave',function()GameTooltip:Hide()end)
 end
 local function page(delta)f.offset=f.offset+delta;f:render()end
 local function readable(key,value)
  if key=='stormbar.opacity'or key=='stormbar.intensity'then return math.floor(value*100+.5)..'%'end
  return tostring(value)
 end
 f:SetScript('OnMouseWheel',function(_,d)page(-d)end)
 local prev=W.button(f,'Previous',88,function()page(-8)end);prev:SetPoint('BOTTOMLEFT',14,10)
 local more=W.button(f,'Next',76,function()page(8)end);more:SetPoint('LEFT',prev,'RIGHT',6,0)
 local revert=W.button(f,'Revert latest',125,function()
  local ok,reason=R.Revert(f.latest)
  f:render();if not ok then note:SetText(reason)end
 end)
 revert:SetPoint('BOTTOMRIGHT',-14,10)
 function f:render()
  local visual=self.list==R.visual
  if visual then profile()end
  local n=#self.list
  self.offset=math.max(0,math.min(self.offset,math.max(0,n-8)))
  title:SetText(visual and 'Recent visual changes' or 'Recent loot and progress')
  note:SetText(n==0 and 'No entries this session.'or ('%d–%d of %d  ·  This session only'):format(self.offset+1,math.min(self.offset+8,n),n))
  if self.offset>0 then prev:Enable()else prev:Disable()end
  if self.offset+8<n then more:Enable()else more:Disable()end
  self.latest=visual and self.list[n] or nil
  if self.latest and self.offset==0 then revert:Show()else revert:Hide()end
  for i,row in ipairs(rows)do
   local entry=self.list[n-self.offset-i+1];row.entry=entry
   if entry then
    row.text:ClearAllPoints();row.text:SetPoint('TOPLEFT',entry.icon and 25 or 0,-5)
    row.text:SetWidth(entry.icon and 270 or 295);row.text:SetText(entry.label)
    if entry.icon then row.icon:SetTexture(entry.icon);row.icon:Show()else row.icon:Hide()end
    if visual then row.value:SetText(readable(entry.key,entry.before)..' → '..readable(entry.key,entry.after))
    else
     local age=math.floor((GetTime()-entry.time)/60)
     row.value:SetText((entry.count or '')..'   '..(age==0 and 'Just now'or age..'m ago'))
    end
    row:Show()
   else row:Hide()end
  end
 end
 return f
end
function R.Open(kind)
 window=window or build()
 window.list,window.offset=R[kind],0
 window:SetScale(E.GetConfigScale());window:render();window:Show();window:Raise()
end
end

-- Compact contextual editor for one tracker entry. Previews never emit emotes.
do
local E=EpochModsStormscion;local T=E.PlayerAuras and E.PlayerAuras.Trackers;local W=E.ConfigWidgets
if not T or not W then return end
local FX=E.AlertEffects
local window
local function index()
 return T.List.FindItem(window.group,window.id)
end
local function set(key,value)
 local i=index();if not i then window:Hide();return end
 local ok,message=T.List.SetAction(window.group,i,key,value)
 if ok==false and message then E.Print(message)end
 window.refresh()
 local f=E.configWindow
 local page=f and f.pages and f.pages[f.selectedTab]
 if page and page.refresh then page.refresh()end
end
local function build()
 local f=CreateFrame('Frame','StormUITrackerEntry',UIParent);window=f;T.entryWindow=f
 f:SetSize(420,306);f:SetPoint('CENTER',UIParent,'CENTER',0,0);f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
 f.uiPopupBounds=true
 f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton');f:SetScript('OnDragStart',function(self)self:StartMoving()end);f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 E.CPA.SetPanelAppearance(f,'window')
 f.title=W.text(f,'Buff entry',14,-14,13,360)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',f,'TOPRIGHT',-3,-3);close:SetScript('OnClick',function()f:Hide()end)
 f:SetScript('OnHide',function(self)
  self.threshold:ClearFocus();self:StopMovingOrSizing();E.HideChoiceMenu();E.HideConfigTooltip(self)
 end)
 f.enabled=W.checkbox(f,'Enable entry',-46,false,function(value)set('enabled',value)end,true)
 f.showIcon=W.checkbox(f,'Show tracker icon',-77,false,function(value)set('showIcon',value)end,true)
 f.choices={}
 local function choice(key,label,y,options,isSound)
  local caption=W.text(f,label,14,y,10,140)
  local button=W.dropdown(f,'',isSound and 186 or 240,function(self)
   local _,item=index();if not item then f:Hide();return end
   E.ResourceChoiceMenu(self,options,item[key],function(value)set(key,value)end)
  end);button:SetPoint('TOPLEFT',f,'TOPLEFT',164,y+4)
  local play
  if isSound then
   play=W.button(f,'Play',48,function()
    local _,item=index();if item then T.PlaySound(item[key])end
   end)
   play:SetPoint('LEFT',button,'RIGHT',6,0)
   W.tip(play,'Play the selected '..label:lower()..'.')
  end
  f.choices[key]={button=button,labels=isSound and FX.SoundLabels or FX.EmoteLabels,caption=caption,play=play}
 end
 local sounds,emotes=FX.SoundChoices,FX.EmoteOptions
 choice('startSound','Start sound',-119,sounds,true);choice('endSound','End sound',-151,sounds,true)
 choice('startEmote','Start emote',-183,emotes);choice('endEmote','End emote',-215,emotes)
 f.castOnly=W.checkbox(f,'Start actions on own successful cast',-245,false,function(value)set('castOnly',value)end,true);f.castOnly.label:SetWidth(365)
 f.thresholdLabel=W.text(f,'Target health below (%)',14,-248,10,144)
 f.threshold=W.editBox(f,66,24);f.threshold:SetPoint('TOPLEFT',f,'TOPLEFT',164,-245)
 f.threshold:SetScript('OnEnterPressed',function(box)set('threshold',tonumber(box:GetText()));box:ClearFocus()end)
 f.threshold:SetScript('OnEscapePressed',function(box)f.refresh();box:ClearFocus()end)
 W.tip(f.threshold,'Set the target health percentage that shows this learned spell.')
 local hint=W.text(f,'Set effect and tint in the spell list. Emotes play on real events.',14,-278,9,390)
 f.refresh=function()
  local _,item=index();if not item then f:Hide();return end
  f.title:SetText(T.List.ItemName(item));f.enabled:SetChecked(item.enabled~=false);f.showIcon:SetChecked(item.showIcon~=false);f.castOnly:SetChecked(not not item.castOnly)
  local cooldown=f.group=='cooldowns'
  local castOnly=f.group=='procs'
  local trigger=f.group=='triggers'
  f:SetHeight(cooldown and 112 or (castOnly or trigger)and 306 or 273)
  hint:SetPoint('TOPLEFT',f,'TOPLEFT',14,(castOnly or trigger)and -278 or -245)
  if trigger then
   f.threshold:SetText(tostring(T.TriggerThreshold(item)));f.thresholdLabel:Show();f.threshold:Show()
  else f.thresholdLabel:Hide();f.threshold:Hide()end
  for key,row in pairs(f.choices)do
   if cooldown then
    row.caption:Hide();row.button:Hide()
    if row.play then row.play:Hide()end
   else
    local value=item[key]
    row.button:SetText(row.labels[value]or 'None');row.caption:Show();row.button:Show()
    if row.play then
     if T.SoundPaths[tonumber(value)or 0]then row.play:Enable()else row.play:Disable()end
     row.play:Show()
    end
   end
  end
  if castOnly then f.castOnly:Show();f.castOnly.label:Show()else f.castOnly:Hide();f.castOnly.label:Hide()end
  if cooldown then hint:Hide()else hint:Show()end
 end
 E.CPA.RegisterEscapeWindow(f)
end
function E.OpenTrackerActions(group,position)
 local item=T.List.GetItems(group)[position];if not item then return end
 if not window then build()end
 window.group=group;window.id=item.id;window:SetScale(E.GetConfigScale());window:SetFrameLevel(E.configWindow:GetFrameLevel()+45);window.refresh();window:Show()
end
local before=E.BeforeProfileChange
E.BeforeProfileChange=function(...)if window then window:Hide()end;if before then return before(...)end end
end

do
(function()
local E=EpochModsStormscion
local I=E.Interface
local N={};E.NativeLayout=N
local original={}
local previews,absolutePreviews,resolved={},{},{}
local hooked=setmetatable({},{__mode='k'})
local inputRoots=setmetatable({},{__mode='k'})
local suppressedInput,inputTargets={},{}
local vehicleExit='VehicleMenuBarLeaveButton'
local standaloneExit='MainMenuBarVehicleLeaveButton'
local minimapHeader='MinimapZoneTextButton'
local backpackAnchor='StormUIBackpackAnchor'
local bagAnchorActive,bagAnchorScale=false,1
local attached={
 ComboFrame='TargetFrame',TargetFrameToT='TargetFrame',FocusFrameToT='FocusFrame',
 PetFrame='PlayerFrame',TotemFrame='PlayerFrame',RuneFrame='PlayerFrame',PlayerFrameAlternateManaBar='PlayerFrame',
}
for i=1,4 do
 local member='PartyMemberFrame'..i
 attached[member..'PetFrame']=member
end
-- These native movers use a single screen anchor that we can safely replace.
local attachable={PlayerFrame=true,TargetFrame=true,FocusFrame=true,CastingBarFrame=true,
 ChatFrame1=true,UIErrorsFrame=true}
for i=1,4 do attachable['PartyMemberFrame'..i]=true end
local ruleFrames={DurabilityFrame=true,QuestTimerFrame=true}
for i=1,3 do ruleFrames['MirrorTimer'..i]=true end
for name in pairs(attachable)do ruleFrames[name]=true end

local visibilityChoices={
 {value=false,label='Default visibility'},
 {value='combat',label='During combat'}, {value='peace',label='Outside combat'},
 {value='target',label='With a target'}, {value='noTarget',label='Without a target'},
 {value='group',label='In a group'}, {value='solo',label='While solo'},
}
local function flag(value)return value==true or value==1 end
local function protected(frame)return frame.IsProtected and flag(frame:IsProtected())end
local function combatVisibilitySafe(frame)
 if protected(frame)then return false end
 if frame.GetChildren then
  for _,child in ipairs({frame:GetChildren()})do if not combatVisibilitySafe(child)then return false end end
 end
 return true
end
function N.CanAttachFrame(name)
 return attachable[name] and _G[name] and not N.LegacyOwns(name)
end
local function canSetRule(name)
 return ruleFrames[name] and _G[name] and not N.LegacyOwns(name)
end
function N.VisibilityChoices(name)
 if not canSetRule(name)then return end
 local safe=combatVisibilitySafe(_G[name])
 local choices={}
 for _,choice in ipairs(visibilityChoices)do
  if safe or (choice.value~='combat'and choice.value~='peace')then choices[#choices+1]=choice end
 end
 return choices
end
function N.VisibilityLabel(rule)
 for _,choice in ipairs(visibilityChoices)do if choice.value==rule then return choice.label end end
 return visibilityChoices[1].label
end
function N.IsVehicleExit(name)
 return name==vehicleExit or name==standaloneExit
end
local function settings()
 local s=E.Settings('interface')
 return s and type(s.nativeLayout)=='table'and s.nativeLayout or nil
end
function N.Get(name)
 local layouts=settings()
 if name==standaloneExit then name=vehicleExit end
 return layouts and layouts[name]
end
local function currentValue(name)
 return previews[name] or N.Get(name)
end
function N.UnmaskedAlpha(name)
 local state=original[name]
 if state and state.frame==_G[name]then return state.ruleAlpha end
end
function N.AttachedTo(name)
 local value=currentValue(name)
 local link=type(value)=='table'and value.attachment
 return attached[name] or (type(link)=='table'and link.target)
end
local function validOffset(value)
 return type(value)=='number'and math.abs(value)<=100000
end
local comboAnchors={
 {value='portrait',label='Portrait arc'}, {value='above',label='Above'}, {value='below',label='Below'},
 {value='left',label='Left'}, {value='right',label='Right'}, {value='legacy',label='Saved position'},
}
local comboEdges={above={'TOP',0,11},below={'BOTTOM',0,-11},left={'LEFT',-10,0},right={'RIGHT',10,0}}
N.ComboOffsetLimit=50
N.LegacyComboOffsetLimit=2048
function N.ComboAnchorChoices(anchor)
 local choices={}
 for _,choice in ipairs(comboAnchors)do
  if choice.value~='legacy'or anchor=='legacy'then choices[#choices+1]=choice end
 end
 return choices
end
local function comboOffset(value,limit)
 return validOffset(value)and math.abs(value)<=limit
end
function N.NormalizeComboPoints(value,legacy)
 local anchor,x,y,hidden
 if value==nil and type(legacy)=='table'then
  local limit=N.LegacyComboOffsetLimit
  x,y=legacy.parentOffsetX,legacy.parentOffsetY
  if not(comboOffset(x,limit)and comboOffset(y,limit))then x,y=legacy.targetOffsetX,legacy.targetOffsetY end
  if comboOffset(x,limit)and comboOffset(y,limit)then anchor='legacy'else x,y=nil,nil end
  hidden=flag(legacy.hidden)
 elseif type(value)=='table'then
  anchor=value.anchor
  if anchor~='legacy'and not comboEdges[anchor]then anchor='portrait'end
  local limit=anchor=='legacy'and N.LegacyComboOffsetLimit or N.ComboOffsetLimit
  x,y=comboOffset(value.x,limit)and value.x,comboOffset(value.y,limit)and value.y
  hidden=flag(value.hidden)
 end
 x,y=x or 0,y or 0
 if not hidden and (not anchor or anchor=='portrait')and x==0 and y==0 then return end
 return {anchor=anchor or 'portrait',x=x,y=y,hidden=hidden or nil}
end
function N.TargetComboPoints(layouts)
 if type(layouts)~='table'then return end
 local target=layouts.TargetFrame
 return N.NormalizeComboPoints(type(target)=='table'and target.comboPoints or nil,layouts.ComboFrame)
end
local function migrateComboPoints(layouts)
 if not layouts or layouts.ComboFrame==nil then return end
 local target=layouts.TargetFrame
 local value=N.TargetComboPoints(layouts)
 if value then
  if type(target)~='table'then target={};layouts.TargetFrame=target end
  if target.comboPoints==nil then target.comboPoints=value end
 end
 layouts.ComboFrame=nil
end
local function attachmentTarget(name,value)
 local link=type(value)=='table'and value.attachment
 if type(link)=='table'and type(link.target)=='string'and validOffset(link.x)and validOffset(link.y)
  and N.CanAttachFrame(name)and N.CanAttachFrame(link.target)then return _G[link.target]end
end
local function proposedAnchors(layouts,edges)
 for name in pairs(attachable)do
  local value
  if layouts then value=layouts[name]else value=currentValue(name)end
  local target=attachmentTarget(name,value)
  if target then edges[_G[name]]=target end
 end
end
-- Follow both the saved graph and the client's parent and anchor dependencies.
-- When replacing a managed point, inspect the stock points it can fall back to.
local function dependsOn(frame,child,edges,seen)
 if not frame then return false end
 if frame==child then return true end
 if seen[frame]then return false end
 seen[frame]=true
 local parent=frame.GetParent and frame:GetParent()
 local name=frame.GetName and frame:GetName()
 local fixed=attached[name]
 if dependsOn(parent,child,edges,seen)or fixed and dependsOn(_G[fixed],child,edges,seen)then return true end
 if edges and dependsOn(edges[frame],child,edges,seen)then return true end
 local state=edges and original[name]
 if state and state.frame==frame and state.customAnchor then
  for _,point in ipairs(state.points)do
   local anchor=point[2]or parent
   if type(anchor)=='string'then anchor=_G[anchor]end
   if dependsOn(anchor,child,edges,seen)then return true end
  end
 elseif frame.GetNumPoints then
  for i=1,frame:GetNumPoints()do
   local _,anchor=frame:GetPoint(i)
   anchor=anchor or parent
   if type(anchor)=='string'then anchor=_G[anchor]end
   if dependsOn(anchor,child,edges,seen)then return true end
  end
 end
 return false
end
function N.CanAttach(name,target)
 if not(N.CanAttachFrame(name)and N.CanAttachFrame(target))then return false end
 local edges={};proposedAnchors(nil,edges)
 local child,parent=_G[name],_G[target]
 edges[child]=parent
 return not dependsOn(parent,child,edges,{})
end
function N.AttachPosition(name,value)
 if name=='ComboFrame'then return end
 local parent=attached[name]and _G[attached[name]]
 if parent and value and value.x and value.y then
  local x,y=parent:GetCenter()
  local px,py=UIParent:GetCenter()
  if x and y and px and py then
   local scale=parent:GetEffectiveScale()/UIParent:GetEffectiveScale()
   value.parentOffsetX=(value.x+px)/scale-x
   value.parentOffsetY=(value.y+py)/scale-y
   value.targetOffsetX,value.targetOffsetY=nil,nil
   value.x,value.y=nil,nil
   return true
  end
 end
end
function N.UpdateAttachment(value)
 local link=value.attachment
 if type(link)~='table'or type(link.target)~='string'then return end
 local parent=_G[link.target]
 if not(parent and validOffset(value.x)and validOffset(value.y))then return end
 local x,y=parent:GetCenter()
 local px,py=UIParent:GetCenter()
 if not(x and y and px and py)then return end
 local scale=parent:GetEffectiveScale()/UIParent:GetEffectiveScale()
 x,y=(value.x+px)/scale-x,(value.y+py)/scale-y
 if not(validOffset(x)and validOffset(y))then return end
 link.x,link.y=x,y
 return true
end
function N.BackpackAnchor()
 if not (ContainerFrame1 and updateContainerFrameAnchors)then return end
 local anchor=_G[backpackAnchor]
 if not anchor then
  anchor=CreateFrame('Frame',backpackAnchor,UIParent)
  anchor:SetSize(158,30);anchor:EnableMouse(false)
 end
 if not bagAnchorActive then
  local x,y=-(CONTAINER_OFFSET_X or 0),CONTAINER_OFFSET_Y or 70
  local point,parent,relative,oldX,oldY=anchor:GetPoint(1)
  if point~='BOTTOMRIGHT'or parent~=UIParent or relative~='BOTTOMRIGHT'or oldX~=x or oldY~=y then
   anchor:ClearAllPoints();anchor:SetPoint('BOTTOMRIGHT',UIParent,'BOTTOMRIGHT',x,y)
  end
 end
 return anchor
end

function N.BackpackGuideSize()
 for _,name in ipairs(ContainerFrame1 and ContainerFrame1.bags or {})do
  local frame=_G[name]
  if frame and frame:GetID()==0 then
   local scale=frame:GetScale()/bagAnchorScale
   return frame:GetWidth()*scale,frame:GetHeight()*scale
  end
 end
 return CONTAINER_WIDTH or 192,BACKPACK_HEIGHT or 240
end

function N.IsCarriedBag(id)
 return type(id)=='number'and id>=0 and id<=(NUM_BAG_SLOTS or 4)
end

local function attachBagColumns()
 if not bagAnchorActive then return end
 local anchor=_G[backpackAnchor]
 local previous,previousCarried,stockX,stockY
 for _,name in ipairs(ContainerFrame1.bags or {})do
  local frame=_G[name]
  local carried=N.IsCarriedBag(frame:GetID())
  local point,parent,relative,x,y=frame:GetPoint(1)
  local root=point=='BOTTOMRIGHT'and relative=='BOTTOMRIGHT'and parent==frame:GetParent()
  local stacked=point=='BOTTOMRIGHT'and relative=='TOPRIGHT'and parent==previous and stockX~=nil
  -- Resolve the stock offsets before moving either side of a mixed column.
  if root then stockX,stockY=x,y
  elseif stacked then stockX,stockY=stockX+x,stockY+previous:GetHeight()+y
  else stockX,stockY=nil,nil end
  if carried then
   local scale=frame:GetScale()
   if bagAnchorScale~=1 then frame:SetScale(scale*bagAnchorScale)end
   if root or stacked and not previousCarried then
    frame:SetPoint(point,anchor,'BOTTOMRIGHT',stockX+(CONTAINER_OFFSET_X or 0)/scale,
     stockY-(CONTAINER_OFFSET_Y or 70)/scale)
   end
  elseif stacked and previousCarried then
   frame:SetPoint(point,frame:GetParent(),'BOTTOMRIGHT',stockX,stockY)
  end
  previous,previousCarried=frame,carried
 end
end

function N.Set(name,value,moved)
 local s=E.Settings('interface')
 if type(s.nativeLayout)~='table'then s.nativeLayout={}end
 if moved then N.AttachPosition(name,value)end
 s.nativeLayout[name==standaloneExit and vehicleExit or name]=value
end
function N.SetPreview(name,value,absolute)
 if name==standaloneExit then name=vehicleExit end
 previews[name],absolutePreviews[name]=value,absolute
end
function N.ClearPreviews()
 if not next(previews)then return end
 for name in pairs(previews)do previews[name],absolutePreviews[name]=nil,nil end
 N.Apply()
end
function N.LegacyOwns(name)
 local opt=MovAny and MovAny.frameOptions and MovAny.frameOptions[name]
 return opt and not opt.disabled and(opt.pos or opt.scale or opt.alpha or opt.hidden)
end
function N.WorldMapWindowed()
 return not(WORLDMAP_SETTINGS and WORLDMAP_WINDOWED_SIZE)or WORLDMAP_SETTINGS.size==WORLDMAP_WINDOWED_SIZE
end
local function captureMinimapArt(button)
 local art=MinimapBorderTop
 if not art then return end
 local points={}
 for i=1,art:GetNumPoints()do points[i]={art:GetPoint(i)}end
 local ax,ay=art:GetCenter()
 local bx,by=button:GetCenter()
 local x,y=1,-3
 if ax and ay and bx and by then
  local scale=button:GetEffectiveScale()/art:GetParent():GetEffectiveScale()
  x,y=ax-bx*scale,ay-by*scale
 end
 return {art=art,points=points,x=x,y=y,alpha=art:GetAlpha()}
end
local function restoreMinimapArtPoints(header)
 if not header or not header.moved then return end
 local art=header.art
 art:ClearAllPoints()
 for _,point in ipairs(header.points)do art:SetPoint(unpack(point,1,5))end
 header.moved=nil
end
local function applyWatchVisibility(frame,state,hidden)
 if hidden then
  if state.watchWasShown==nil then state.watchWasShown=not not frame:IsShown()end
  -- The native quest links remain clickable when only the parent's alpha is zero.
  if frame:IsShown()then frame:Hide()end
 elseif state.watchWasShown~=nil then
  local wasShown=state.watchWasShown;state.watchWasShown=nil
  if WatchFrame_Update then WatchFrame_Update()
  elseif wasShown then frame:Show()end
 end
end
local function collectInputTargets(frame)
 if inputTargets[frame]then return end
 inputTargets[frame]=true
 if frame.GetChildren then
  for _,child in ipairs({frame:GetChildren()})do collectInputTargets(child)end
 end
end
local function refreshInput(combat)
 for name,state in pairs(original)do
  if state.inputHidden and name~='WatchFrame'then collectInputTargets(state.frame)end
 end
 -- A child can belong to more than one managed layout. Restore it only
 -- after it leaves the union of hidden frames.
 for frame,state in pairs(suppressedInput)do
  if not inputTargets[frame]and (not combat or not protected(frame))then
   if state.mouse then frame:EnableMouse(true)end
   if state.wheel then frame:EnableMouseWheel(true)end
   suppressedInput[frame]=nil
  end
 end
 for frame in pairs(inputTargets)do
  local mouse=frame.IsMouseEnabled and frame:IsMouseEnabled()
  local wheel=frame.IsMouseWheelEnabled and frame:IsMouseWheelEnabled()
  if (mouse or wheel)and (not combat or not protected(frame))then
   local state=suppressedInput[frame]or {};suppressedInput[frame]=state
   if mouse then state.mouse=true;frame:EnableMouse(false)end
   if wheel then state.wheel=true;frame:EnableMouseWheel(false)end
  end
  inputTargets[frame]=nil
 end
end
local function restorePoints(frame,points)
 local x,y=frame:GetCenter()
 frame:ClearAllPoints()
 local restored=false
 for _,point in ipairs(points)do
  local relative=point[2]or frame:GetParent()
  if type(relative)=='string'then relative=_G[relative]end
  if not dependsOn(relative,frame,nil,{})then
   frame:SetPoint(unpack(point,1,5));restored=true
  end
 end
 if not restored and #points>0 then
  local px,py=UIParent:GetCenter()
  local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
  frame:SetPoint('CENTER',UIParent,'CENTER',x and px and x-px*scale or 0,y and py and y-py*scale or 0)
 end
end
local function restore(frame,state,keepPoints)
 local header=state.minimapArt
 restoreMinimapArtPoints(header)
 if header and header.hidden then header.art:SetAlpha(header.alpha)end
 if state.scaled then frame:SetScale(state.scale)end
 if state.moved and not keepPoints then restorePoints(frame,state.points)end
 if state.resized then frame:SetSize(state.width,state.height)end
 if state.alphaOwned then frame:SetAlpha(state.ruleAlpha or state.alpha)end
 if state.watchWasShown~=nil then applyWatchVisibility(frame,state,false)end
end
local function sameAnchor(frame,index,point,x,y,anchor)
 local p,parent,relative,xx,yy=frame:GetPoint(index)
 return p==point and parent==(anchor or UIParent)and relative=='CENTER'and xx==x and yy==y
end
local comboHost,comboState,comboEditing
local function comboPoint(frame,point,owner,relative,x,y)
 local p,parent,r,xx,yy=frame:GetPoint(1)
 if frame:GetNumPoints()==1 and p==point and parent==owner and r==relative and (xx or 0)==x and (yy or 0)==y then return end
 frame:ClearAllPoints();frame:SetPoint(point,owner,relative,x,y)
end
local function positionCombo(state,owner,value)
 local anchor=value and value.anchor or 'portrait'
 local x,y=value and value.x or 0,value and value.y or 0
 local edge=comboEdges[anchor]
 if edge then
  comboPoint(state.frame,'CENTER',owner,edge[1],edge[2]+x,edge[3]+y)
 elseif anchor=='legacy'then
  comboPoint(state.frame,'CENTER',owner,'CENTER',x,y)
 else
  comboPoint(state.frame,'TOPRIGHT',owner,'TOPRIGHT',x-44,y-9)
 end
 local vertical=anchor=='left'or anchor=='right'
 local arrangement=edge and (vertical and 'vertical'or 'horizontal')or 'arc'
 if state.arrangement==arrangement then return end
 for i,point in ipairs(state.points)do
  local along=(i-3)*14
  if arrangement=='arc'then
   if state.stock then restorePoints(point,state.stock[i])end
  else
   comboPoint(point,'TOPLEFT',state.frame,'CENTER',vertical and -6 or along-6,vertical and 8-along or 8)
  end
 end
 state.arrangement=arrangement
end
local function maskCombo(value)
 if not comboState or not comboHost or InCombatLockdown()and protected(comboHost)then return end
 local alpha=(comboEditing or value and value.hidden)and 0 or 1
 if comboHost:GetAlpha()~=alpha then comboHost:SetAlpha(alpha)end
end
function N.SetComboSampleEditing(editing)
 if comboEditing==editing then return end
 comboEditing=editing
 local preview=not InCombatLockdown()and previews.TargetFrame
 if preview then maskCombo(N.NormalizeComboPoints(preview.comboPoints))
 else maskCombo(N.TargetComboPoints(settings()))end
end
local function applyCombo(value)
 local frame,owner=ComboFrame,TargetFrame
 if comboState and (comboState.frame~=frame or not owner or N.LegacyOwns('ComboFrame'))then
  local old=comboState
  if old.frame:GetParent()==comboHost then
   old.frame:SetParent(old.parent)
   if not N.LegacyOwns('ComboFrame')then
    old.frame:SetScale(old.scale);restorePoints(old.frame,old.rootPoints)
   end
   if old.arrangement~='arc'then
    for i,point in ipairs(old.points)do restorePoints(point,old.stock[i])end
   end
  end
  comboState=nil
 end
 if not(frame and owner)or N.LegacyOwns('ComboFrame')then return end
 if not comboState then
  if dependsOn(owner,frame,nil,{})then return end
  comboState={frame=frame,parent=frame:GetParent(),scale=frame:GetScale(),rootPoints={},points={},stock={},arrangement='arc'}
  for i=1,frame:GetNumPoints()do comboState.rootPoints[i]={frame:GetPoint(i)}end
  for i=1,5 do
   local point=_G['ComboPoint'..i]
   if not point then break end
   comboState.points[i]=point;comboState.stock[i]={}
   for j=1,point:GetNumPoints()do comboState.stock[i][j]={point:GetPoint(j)}end
  end
 end
 -- The wrapper inherits target opacity and visibility. Blizzard still owns the
 -- combo frame's Show/Hide, point highlights and fade alpha.
 if not comboHost then comboHost=CreateFrame('Frame',nil,owner)end
 if comboHost:GetParent()~=owner then comboHost:SetParent(owner)end
 if frame:GetParent()~=comboHost then frame:SetParent(comboHost)end
 if frame:GetScale()~=1 then frame:SetScale(1)end
 positionCombo(comboState,owner,value)
 maskCombo(value)
end
function N.UpdateComboSample(guide,owner,value)
 local sample=guide.comboSample
 if not sample then
  local host=CreateFrame('Frame',nil,guide)
  host:SetPoint('CENTER',guide,'CENTER')
  local frame=CreateFrame('Frame',nil,host)
  frame:SetSize(ComboFrame:GetWidth(),ComboFrame:GetHeight())
  sample={host=host,frame=frame,points={},stock={}};guide.comboSample=sample
  local art=[[Interface\ComboFrame\ComboPoint]]
  for i,offset in ipairs({{0,0},{7,-8},{12,-18},{14,-29},{12.5,-40}})do
   local point=CreateFrame('Frame',nil,frame);point:SetSize(i==5 and 15 or 12,i==5 and 18 or 12)
   sample.points[i]=point
   sample.stock[i]={{'TOPRIGHT',frame,'TOPRIGHT',unpack(offset)}}
   local background=point:CreateTexture(nil,'BACKGROUND');background:SetTexture(art)
   background:SetSize(12,16);background:SetPoint('TOPLEFT',point,'TOPLEFT');background:SetTexCoord(0,.375,0,1)
   local fill=point:CreateTexture(nil,'ARTWORK');fill:SetTexture(art)
   fill:SetSize(8,16);fill:SetPoint('TOPLEFT',point,'TOPLEFT',2,0);fill:SetTexCoord(.375,.5625,0,1)
  end
 end
 sample.host:SetSize(owner:GetWidth(),owner:GetHeight())
 sample.host:SetScale(owner:GetEffectiveScale()/guide:GetEffectiveScale())
 positionCombo(sample,sample.host,value)
 sample.frame:SetAlpha(value and value.hidden and .35 or 1)
 sample.host:Show()
end
local function applyMinimapArt(header,frame,moved,hidden)
 if not header then return end
 local art=header.art
 if moved then
  if art:GetNumPoints()~=1 or not sameAnchor(art,1,'CENTER',header.x,header.y,frame)then
   art:ClearAllPoints();art:SetPoint('CENTER',frame,'CENTER',header.x,header.y)
  end
  header.moved=true
 end
 if hidden then
  if art:GetAlpha()~=0 then art:SetAlpha(0)end
 elseif header.hidden then art:SetAlpha(header.alpha)end
 header.hidden=hidden
end
local function positionWatchFrame(frame,state,value,relative)
 -- WatchFrame lays out whole objectives against its bottom edge. Keep the
 -- native stretched height when taking over the top and bottom anchors.
 local edge=math.max(1,UIParent:GetHeight()/2-4)
 local height=math.min(math.max(1,value.height or state.watchHeight or state.height)*relative,edge*2)
 local center=math.max(-edge+height/2,math.min(edge-height/2,value.y))
 local x=value.x/relative+(value.width or state.width)/2
 local top,bottom=(center+height/2)/relative,(center-height/2)/relative
 if frame:GetNumPoints()~=2 or not sameAnchor(frame,1,'TOPRIGHT',x,top)or not sameAnchor(frame,2,'BOTTOMRIGHT',x,bottom)then
  frame:ClearAllPoints()
  frame:SetPoint('TOPRIGHT',UIParent,'CENTER',x,top)
  frame:SetPoint('BOTTOMRIGHT',UIParent,'CENTER',x,bottom)
 end
end
local function positionFrame(name,state,value)
 local frame=state.frame
 local owner=attached[name]
 local parent=owner and _G[owner]
 local dragging=previews[name]==value and value.x and value.y
 if parent and not dragging then
  local x=value.parentOffsetX or value.targetOffsetX
  local y=value.parentOffsetY or value.targetOffsetY
  if not (x and y)and N.AttachPosition(name,value)then
   x,y=value.parentOffsetX,value.parentOffsetY
  end
  if x and y then
   local scale=parent:GetEffectiveScale()/frame:GetEffectiveScale()
   x,y=x*scale,y*scale
   if frame:GetNumPoints()~=1 or not sameAnchor(frame,1,'CENTER',x,y,parent)then
    frame:ClearAllPoints();frame:SetPoint('CENTER',parent,'CENTER',x,y)
   end
   state.moved=true
   return
  end
 end
 if validOffset(value.x)and validOffset(value.y)and (dragging or not parent)then
  local relative=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
  if name=='WatchFrame'then positionWatchFrame(frame,state,value,relative)
  else
   local x,y=value.x/relative,value.y/relative
   if frame:GetNumPoints()~=1 or not sameAnchor(frame,1,'CENTER',x,y)then
    frame:ClearAllPoints();frame:SetPoint('CENTER',UIParent,'CENTER',x,y)
   end
   state.appliedX,state.appliedY=x,y
  end
  state.moved=true
 elseif state.moved then
  restoreMinimapArtPoints(state.minimapArt)
  restorePoints(frame,state.points)
  state.moved=nil
 end
end
local function positionCustom(state,value,parent)
 local frame=state.frame
 if not parent:GetCenter()or dependsOn(parent,frame,nil,{})then return false end
 local scale=parent:GetEffectiveScale()/frame:GetEffectiveScale()
 local x,y=value.attachment.x*scale,value.attachment.y*scale
 if frame:GetNumPoints()~=1 or not sameAnchor(frame,1,'CENTER',x,y,parent)then
  frame:ClearAllPoints();frame:SetPoint('CENTER',parent,'CENTER',x,y)
 end
 state.moved,state.customAnchor=true,parent
 return true
end
local function positionAttached(name,parents,layouts)
 local state,parent=original[name],parents[name]
 if not(state and parent)then return end
 parents[name]=nil
 positionAttached(parent:GetName(),parents,layouts)
 if not positionCustom(state,layouts[name],parent)then
  state.customAnchor=nil
  positionFrame(name,state,layouts[name])
 end
end
local function visibilityRule(name,value,frame)
 local rule=value.visibilityRule
 if not rule or not canSetRule(name)then return end
 if rule=='combat'or rule=='peace'then
  if combatVisibilitySafe(frame)then return rule end
 elseif rule=='target'or rule=='noTarget'or rule=='group'or rule=='solo'then return rule end
end
local function ruleHides(rule,combat)
 if rule=='combat'then return not combat end
 if rule=='peace'then return combat end
 if rule=='target'or rule=='noTarget'then
  if UnitExists then return flag(UnitExists('target'))~=(rule=='target')end
 elseif rule=='group'or rule=='solo'then
  if GetNumRaidMembers and GetNumPartyMembers then
   local grouped=GetNumRaidMembers()>0 or GetNumPartyMembers()>0
   return grouped~=(rule=='group')
  end
 end
end
local function applyVisibility(name,state,value,rule,combat)
 local frame=state.frame
 local hiddenByRule=ruleHides(rule,combat)
 local managed=value.hidden~=nil or value.alpha~=nil
 if hiddenByRule and not state.alphaOwned then state.ruleAlpha=frame:GetAlpha()end
 state.hidden,state.opacity=value.hidden or hiddenByRule,value.alpha
 if managed or hiddenByRule then
  local alpha=state.hidden and 0 or value.alpha or state.ruleAlpha or state.alpha
  if frame:GetAlpha()~=alpha then frame:SetAlpha(alpha)end
  state.alphaOwned=true
 elseif state.alphaOwned then
  frame:SetAlpha(state.ruleAlpha or state.alpha);state.alphaOwned=nil
 end
 if not hiddenByRule then state.ruleAlpha=nil end
 state.inputHidden,state.rule=value.hidden or value.alpha==0 or hiddenByRule,rule
 if (managed or rule)and not hooked[frame]and hooksecurefunc and not combat then
  hooked[frame]=true
  hooksecurefunc(frame,'SetAlpha',function(self,alpha)
   local record=original[name]
   if record and record.frame==self then
    local limit=record.hidden and 0 or record.opacity
    if limit and alpha>limit and (not InCombatLockdown()or not protected(self))then self:SetAlpha(limit)end
   end
  end)
 end
end
local hasRules
local function applyLayouts(layouts)
 local fullMap=not N.WorldMapWindowed()
 local edges,parents={},{}
 proposedAnchors(layouts,edges)
 for name in pairs(attachable)do
  local frame=_G[name]
  local parent=frame and edges[frame]
  if parent and not absolutePreviews[name] and not dependsOn(parent,frame,edges,{})then parents[name]=parent end
 end
 for name,state in pairs(original)do
  if state.customAnchor and parents[name]~=state.customAnchor and not N.LegacyOwns(name)then
   local frame=state.frame
   local _,parent=frame:GetPoint(1)
   if parent==state.customAnchor then frame:ClearAllPoints()end
   state.customAnchor=nil
  end
 end
 for name,state in pairs(original)do
  local frame=_G[name]
  local fullscreen=fullMap and name=='WorldMapFrame'
  if frame~=state.frame or type(layouts[name])~='table'or N.LegacyOwns(name)or fullscreen then
   original[name]=nil
   if frame==state.frame and not N.LegacyOwns(name)then restore(frame,state,fullscreen)end
  end
 end
 -- Set all scales before computing absolute anchors for nested unit frames.
 for name,value in pairs(layouts)do
  local frame=_G[name]
  if name~='ComboFrame'and type(value)=='table'and frame and frame.GetNumPoints and frame.SetScale and not N.LegacyOwns(name)
   and (name~='WorldMapFrame'or not fullMap)then
   local state=original[name]
   if not state then
    local points={}
    for i=1,frame:GetNumPoints()do points[i]={frame:GetPoint(i)}end
    state={frame=frame,points=points,scale=frame:GetScale(),alpha=frame:GetAlpha(),
     width=frame:GetWidth(),height=frame:GetHeight()}
    if name==minimapHeader then state.minimapArt=captureMinimapArt(frame)end
    original[name]=state
   end
   -- Vehicle skins and the standalone exit can publish fresh stock anchors
   -- after login. Keep those anchors for a later layout reset.
   if (N.IsVehicleExit(name)or name=='DurabilityFrame')and state.moved and frame:GetNumPoints()>0
    and not sameAnchor(frame,1,'CENTER',state.appliedX,state.appliedY)then
    state.points={}
    for i=1,frame:GetNumPoints()do state.points[i]={frame:GetPoint(i)}end
   end
   -- Blizzard can lay out the WatchFrame after our first apply at login.
   -- Refresh the native budget whenever its screen-edge anchor reappears.
   if name=='WatchFrame'and frame.GetTop and frame.GetBottom and frame:GetNumPoints()==2
    and select(3,frame:GetPoint(2))=='BOTTOMRIGHT'then
    local top,bottom=frame:GetTop(),frame:GetBottom()
    if top and bottom and top>bottom then
     state.watchHeight=(top-bottom)*frame:GetScale()/state.scale
     if state.moved then state.points={{frame:GetPoint(1)},{frame:GetPoint(2)}} end
    end
   end
   if value.scale then
    if frame:GetScale()~=value.scale then frame:SetScale(value.scale)end
    state.scaled=true
   elseif state.scaled then frame:SetScale(state.scale);state.scaled=nil
   end
  end
 end
 -- Convert old screen positions after the owner has reached its saved position.
 for name,state in pairs(original)do
  if not attached[name]and not parents[name]then positionFrame(name,state,layouts[name])end
 end
 for name in pairs(parents)do positionAttached(name,parents,layouts)end
 for name in pairs(attached)do
  local state=original[name]
  if state then positionFrame(name,state,layouts[name])end
 end
 hasRules=false
 for name,state in pairs(original)do
   local frame,value=state.frame,layouts[name]
   if value.width or value.height then
    local width,height=value.width or state.width,value.height or state.height
    if frame:GetWidth()~=width or frame:GetHeight()~=height then frame:SetSize(width,height)end
    state.resized=true
   elseif state.resized then frame:SetSize(state.width,state.height);state.resized=nil
   end
   local rule=visibilityRule(name,value,frame)
   hasRules=hasRules or rule~=nil
   applyVisibility(name,state,value,rule,false)
   if name=='WatchFrame'then applyWatchVisibility(frame,state,state.inputHidden)end
   if (rule or state.inputHidden or name=='DurabilityFrame'and state.moved)and frame.HookScript and not inputRoots[frame]then
    inputRoots[frame]=true
    frame:HookScript('OnShow',function(self)
     local record=original[name]
     if not record or record.frame~=self then return end
     if name=='WatchFrame'and record.inputHidden and self.IsProtected and not self:IsProtected()then
      applyWatchVisibility(self,record,true)
     elseif record.inputHidden or name=='DurabilityFrame'and record.moved then N.Apply()end
    end)
   end
   applyMinimapArt(state.minimapArt,frame,state.moved,state.inputHidden)
 end
 applyCombo(N.TargetComboPoints(layouts))
 refreshInput()
end
local empty={}
local pending,applying,lastError
local function finishApply(ok,err)
 applying=nil
 if not ok and err~=lastError then E.Print('Native layout: '..tostring(err))end
 lastError=not ok and err or nil
end
local function applyRules(combat)
 local changed
 for name,state in pairs(original)do
  local value=currentValue(name)
  value=type(value)=='table'and value or empty
  local frame=state.frame
  if (state.rule or value.visibilityRule)and frame==_G[name]and not N.LegacyOwns(name)
   and (not combat or combatVisibilitySafe(frame))then
   local rule=visibilityRule(name,value,frame)
   applyVisibility(name,state,value,rule,combat)
   changed=true
  end
 end
 if changed then refreshInput(combat)end
end
local function refreshRules()
 if applying or not hasRules then return end
 applying=true
 finishApply(pcall(applyRules,InCombatLockdown()))
end
function N.Apply()
 if applying then return end
 if InCombatLockdown()then pending=true;refreshRules();return end
 local layouts=settings()
 migrateComboPoints(layouts)
 if next(previews)or layouts and layouts[vehicleExit]then
  for name in pairs(resolved)do resolved[name]=nil end
  for name,value in pairs(layouts or empty)do resolved[name]=value end
  for name,value in pairs(previews)do resolved[name]=value end
  resolved[standaloneExit]=resolved[vehicleExit]
  layouts=resolved
 end
 if not layouts and not next(original)and not (ComboFrame and TargetFrame or comboState)then return end
 pending=nil
 applying=true
 local storm=E.StormBar
 if storm and storm.ReleaseEdgePositions then storm.ReleaseEdgePositions()end
 if layouts and layouts[backpackAnchor]then N.BackpackAnchor()end
 local ok,err=pcall(applyLayouts,layouts or empty)
 local active=not not(original[backpackAnchor]and original[backpackAnchor].moved)
 local scale=active and _G[backpackAnchor]:GetScale()or 1
 if ok and (active~=bagAnchorActive or scale~=bagAnchorScale)then
  bagAnchorActive,bagAnchorScale=active,scale
  if ContainerFrame1 and ContainerFrame1.bags and #ContainerFrame1.bags>0 then
   ok,err=pcall(updateContainerFrameAnchors)
  end
 end
 finishApply(ok,err)
 if storm and storm.QueueEdges then storm.QueueEdges()end
end
function N.RefreshVehicleExit()
 if original[vehicleExit] or original[standaloneExit] or previews[vehicleExit] or N.Get(vehicleExit)then N.Apply()end
end
function N.ReleaseMinimapHeader()
 local state=original[minimapHeader]
 if state then
  original[minimapHeader]=nil
  restore(state.frame,state)
 end
end
function N.RefreshMinimapHeader()
 if previews[minimapHeader] or N.Get(minimapHeader) then N.Apply()end
end
local apply=I and I.ApplySettings
if apply then I.ApplySettings=function(...)apply(...);N.Apply()end end
local driver=CreateFrame('Frame')
if type(UIParent_ManageFramePositions)=='function' and hooksecurefunc then
 hooksecurefunc('UIParent_ManageFramePositions',function()
  if next(original)then N.Apply()end
  local storm=E.StormBar
  if storm and storm.QueueEdges then storm.QueueEdges()end
 end)
end
if hooksecurefunc then
 if type(updateContainerFrameAnchors)=='function'then
  hooksecurefunc('updateContainerFrameAnchors',function()
   attachBagColumns()
   local storm=E.StormBar
   if storm and storm.QueueEdges then storm.QueueEdges()end
  end)
 end
 if type(VehicleMenuBar_SetSkin)=='function'then
  hooksecurefunc('VehicleMenuBar_SetSkin',N.RefreshVehicleExit)
 end
 local function applyWorldMap()
  if original.WorldMapFrame or previews.WorldMapFrame or N.Get('WorldMapFrame')then N.Apply()end
 end
 for _,method in ipairs({'WorldMapFrame_SetMiniMode','WorldMap_ToggleSizeUp'})do
  if type(_G[method])=='function'then hooksecurefunc(method,applyWorldMap)end
 end
 if WorldMapFrame and WorldMapFrame.HookScript then WorldMapFrame:HookScript('OnShow',applyWorldMap)end
end
driver:RegisterEvent('PLAYER_ENTERING_WORLD')
driver:RegisterEvent('PLAYER_REGEN_DISABLED')
driver:RegisterEvent('PLAYER_REGEN_ENABLED')
driver:RegisterEvent('PLAYER_TARGET_CHANGED')
driver:RegisterEvent('PARTY_MEMBERS_CHANGED')
driver:RegisterEvent('RAID_ROSTER_UPDATE')
driver:RegisterEvent('UI_SCALE_CHANGED')
driver:RegisterEvent('DISPLAY_SIZE_CHANGED')
driver:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED'then if pending then N.Apply()else refreshRules()end
 elseif event=='PLAYER_REGEN_DISABLED'or event=='PLAYER_TARGET_CHANGED'or event=='PARTY_MEMBERS_CHANGED'or event=='RAID_ROSTER_UPDATE'then
  refreshRules()
 elseif event=='PLAYER_ENTERING_WORLD'then driver:RegisterEvent('ADDON_LOADED');N.Apply()
 elseif settings()or next(previews)or ComboFrame and TargetFrame then N.Apply()end
end)
end)()
end

;(function()
-- Temporary drag/scale handles over existing complete module previews.
-- Temporary controls above the live frames. Changes stay in the setup draft.
do
local E=EpochModsStormscion;local S=E.Setup
if not S then return end
local N=E.NativeLayout
local minimapHeader='MinimapZoneTextButton'
local backpackAnchor='StormUIBackpackAnchor'
local handles={};S.handles=handles
local legacyPreviews={}
local WHITE=[[Interface\Buttons\WHITE8X8]]
local function clone(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function uiScale()return UIParent:GetEffectiveScale()end
local function maReady()
 return MovAny and type(MovAny.frameOptions)=='table'and type(MovAny.GetFrameOptions)=='function'and type(MovAny.SyncFrame)=='function'
end
local function nativeFrame(name)
 if N and not N.LegacyOwns(name)then
  local f=_G[name]
  return f and f.SetScale and f.GetCenter and f.EnableMouse and f
 end
 if not maReady()or(MovAny.NoMove and MovAny.NoMove[name])then return end
 local frame=_G[name]
 if frame and (not MovAny.IsValidObject or MovAny:IsValidObject(frame,true))then return frame end
end
local function nativeCanScale(name)
 if name==minimapHeader then return false end
 if N and not N.LegacyOwns(name)then return true end
 return not((MovAny.NoScale and MovAny.NoScale[name])or(MovAny.ScaleWH and MovAny.ScaleWH[name]))
end
local function usesMapSample(name)
 return name=='WorldMapFrame'and N and N.WorldMapWindowed and not N.WorldMapWindowed()and not N.LegacyOwns(name)
end
local function mapSample()
 local saved=N.Get('WorldMapFrame')
 local scale=saved and saved.scale or 1
 -- The native windowed layouts share height and differ only in frame width.
 local width=WORLDMAP_SETTINGS.advanced and 593 or 623
 return saved and saved.x or 0,saved and saved.y or 0,width,437,scale
end
local function nativeOffset(name,frame,px,py)
 local x,y=frame:GetCenter()
 if x and y then
  local relative=frame:GetEffectiveScale()/uiScale()
  return x*relative-px,y*relative-py
 end
 if N and N.IsVehicleExit(name)then return -245,54-py end
 return 0,0
end
function S.StageNative(name,dx,dy,factor)
 if not S.active or InCombatLockdown()then return false,'Move native samples during setup outside combat.'end
 local f=nativeFrame(name)
 if not f then return false,'This native frame is unavailable.'end
 local m=S.moves[name]
 if not m then
  local px,py=UIParent:GetCenter()
  local legacy=not N or N.LegacyOwns(name)
  if not(px and py)or(legacy and not f:GetCenter())then return false,'Native frame geometry is not available.'end
  local effective=f:GetEffectiveScale()
  local x,y=nativeOffset(name,f,px,py)
  m={ma=legacy and MovAny or nil,options=legacy and MovAny.frameOptions or nil,frame=f,scale=f:GetScale(),effective=effective,
   x=x*uiScale(),y=y*uiScale(),dx=0,dy=0,factor=1}
  if usesMapSample(name)then
   local sx,sy,_,_,scale=mapSample()
   m.x,m.y,m.scale=sx*uiScale(),sy*uiScale(),scale
  end
  S.moves[name]=m
 elseif N and not m.ma and m.previewValue and not m.previewAbsolute and f:GetCenter()
   and (m.previewValue.attachment or m.previewValue.parentOffsetX and not m.previewValue.x)then
  local px,py=UIParent:GetCenter()
  if px and py then
   local x,y=nativeOffset(name,f,px,py)
   m.x,m.y=x*uiScale()-m.dx,y*uiScale()-m.dy
  end
 end
 m.dx=m.dx+(dx or 0);m.dy=m.dy+(dy or 0)
 if factor and factor~=1 and nativeCanScale(name)then
  local low,high=.25,2
  if name==backpackAnchor then low,high=.5,1.5 end
  local scale=math.max(low,math.min(high,m.scale*m.factor*factor))
  if name==backpackAnchor then
   local change=(scale-m.scale*m.factor)*uiScale()/2
   m.dx=m.dx-f:GetWidth()*change;m.dy=m.dy+f:GetHeight()*change
  end
  m.factor=scale/m.scale
 end
 return true
end
function S.StageNativeVisibility(name,hidden)
 if (not N or N.LegacyOwns(name))and(not maReady()or(MovAny.NoHide and MovAny.NoHide[name]))then return false,'Visibility for this native frame is unavailable.'end
 local ok,message=S.StageNative(name,0,0,1)
 if ok then S.moves[name].hidden=not not hidden end
 return ok,message
end
local function legacyGeometry(m,scale,x,y)
 local f,ma=m.frame,m.ma
 local lockedPoint,lockedScale=f.MAPoint,f.MAScaled
 if scale and f:GetScale()~=scale then
  if lockedScale then ma:UnlockScale(f)end
  f:SetScale(scale)
  if lockedScale then ma:LockScale(f)end
 end
 if lockedPoint then ma:UnlockPoint(f)end
 f:ClearAllPoints()
 if x then
  local effective=f:GetEffectiveScale()
  f:SetPoint('CENTER',UIParent,'CENTER',x/effective,y/effective)
 else
  for _,point in ipairs(m.legacyPoints)do f:SetPoint(unpack(point,1,5))end
 end
 if lockedPoint then ma:LockPoint(f)end
end
local function previewLegacyOpacity(m)
 local frame=m.frame
 if not m.legacyOpacity then
  local original={alpha=frame:GetAlpha(),children={}}
  for _,child in pairs(frame.attachedChildren or {})do original.children[child]=child:GetAlpha()end
  m.legacyOpacity=original
 end
 frame:SetAlpha(m.alpha)
 for child in pairs(m.legacyOpacity.children)do child:SetAlpha(m.alpha)end
 if frame.OnMAAlpha then frame:OnMAAlpha(m.alpha)end
end
local function restoreLegacyPreviews()
 if InCombatLockdown()then return end
 for name,m in pairs(legacyPreviews)do
  if m.frame==_G[name] and m.ma==MovAny and m.options==MovAny.frameOptions then
   if m.legacyPoints then legacyGeometry(m,m.scale)end
   local original=m.legacyOpacity
   if original then
    m.frame:SetAlpha(original.alpha)
    if m.frame.OnMAAlpha then m.frame:OnMAAlpha(original.alpha)end
    for child,alpha in pairs(original.children)do child:SetAlpha(alpha)end
    m.legacyOpacity=nil
   end
  end
  legacyPreviews[name]=nil
 end
end
function S.RestoreNativePreviews()
 if N then N.ClearPreviews()end
 restoreLegacyPreviews()
 for _,m in pairs(S.moves)do m.liveGeometry,m.previewAbsolute,m.needsReplay=nil,nil,nil end
end
local function nativeValues(name,m,dx,dy,factor,dragging)
 local value=m.previewValue
 if dragging and value then value=clone(value)end
 if not value then value=clone(N.Get(name)or{})end
 if m.comboPoints then value.comboPoints=m.comboPoints end
 local geometry=dx~=0 or dy~=0 or factor~=1 or m.hasGeometry
 if geometry then
  value.x,value.y=(m.x+dx)/uiScale(),(m.y+dy)/uiScale()
  value.scale=m.scale*factor
 end
 if m.hidden~=nil then value.hidden=m.hidden end
 if m.alpha~=nil then value.alpha=m.alpha end
 if m.width~=nil then value.width=m.width end
 if m.height~=nil then value.height=m.height end
 if not dragging then m.previewValue,m.hasGeometry=value,geometry end
 return value,geometry
end
local function previewNative(name,dx,dy,factor,dragging)
 local m=S.moves[name]
 if not m or InCombatLockdown()then return end
 if m.ma then
  if m.ma~=MovAny or m.options~=MovAny.frameOptions then return end
  if dx~=0 or dy~=0 or factor~=1 or m.legacyPoints then
   if not m.legacyPoints then
    m.legacyPoints={}
    for i=1,m.frame:GetNumPoints()do m.legacyPoints[i]={m.frame:GetPoint(i)}end
   end
   legacyGeometry(m,m.scale*factor,m.x+dx,m.y+dy)
  end
  if m.alpha~=nil then previewLegacyOpacity(m)end
  if m.comboPoints then N.SetPreview(name,{comboPoints=m.comboPoints})end
  legacyPreviews[name]=m
 elseif N then
  local value,geometry=nativeValues(name,m,dx,dy,factor,dragging)
  m.previewAbsolute=geometry and (dragging or value.attachment~=nil)or nil
  N.SetPreview(name,value,value.attachment and m.previewAbsolute)
 end
 m.liveGeometry=true
end
local function settleNativePreview(name)
 local m=S.moves[name]
 local value=m and not m.ma and m.previewValue
 if not value or not N then return end
 if value.attachment then
  if not m.previewAbsolute then return end
  N.UpdateAttachment(value)
  m.previewAbsolute=nil
  N.SetPreview(name,value)
  return true
 end
 return N.AttachPosition and N.AttachPosition(name,value)
end
local function replayNative(name,m)
 if m.ma then previewNative(name,m.dx,m.dy,m.factor)
 elseif N and m.previewValue then N.SetPreview(name,m.previewValue);m.liveGeometry=true
 elseif N then
  N.SetPreview(name,nil)
  if m.dx~=0 or m.dy~=0 or m.factor~=1 or m.hidden~=nil or m.alpha~=nil then
   previewNative(name,m.dx,m.dy,m.factor);settleNativePreview(name)
  end
 end
 m.previewAbsolute,m.needsReplay=nil,nil
end
function S.CommitMoves()
 if InCombatLockdown()then return false,'Apply native layout outside combat.'end
 for name,m in pairs(S.moves)do
  if m.frame~=_G[name]or(m.ma and(not maReady()or m.ma~=MovAny or m.options~=MovAny.frameOptions))then
   return false,'The native frame provider changed during arrangement. Reopen Arrange Frames.'
  end
  if (m.attachmentChanged or m.visibilityChanged)and N.LegacyOwns(name)then
   return false,'The native frame provider changed during arrangement. Reopen Arrange Frames.'
  end
  if m.comboPoints and N.LegacyOwns('ComboFrame')then
   return false,'MoveAnything now controls the native combo points. Reopen Arrange Frames.'
  end
 end
 restoreLegacyPreviews()
 local applied={}
 local ok,err=pcall(function()
  for name,m in pairs(S.moves)do
   local moved=m.dx~=0 or m.dy~=0 or m.factor~=1
   if m.ma and(moved or m.hidden~=nil or m.alpha~=nil)then
    local old=clone(MovAny.frameOptions[name]);local opt=clone(MovAny:GetFrameOptions(name,true,true))
    opt.disabled=nil
    if m.factor~=1 then opt.scale=m.scale*m.factor end
    if moved then
     opt.pos={'CENTER','UIParent','CENTER',(m.x+m.dx)/(m.effective*m.factor),(m.y+m.dy)/(m.effective*m.factor)}
    end
    if m.hidden~=nil then opt.hidden=m.hidden or nil end
    if m.alpha~=nil then opt.alpha=m.alpha end
    applied[#applied+1]={name=name,old=old,new=opt}
    if old and old.hidden and m.hidden==false and MovAny.ShowFrame then MovAny:ShowFrame(m.frame,true)end
    MovAny.frameOptions[name]=opt;MovAny:SyncFrame(name)
   end
  end
 end)
 if not ok then
  for i=#applied,1,-1 do local a=applied[i]
   if MovAny.ResetAll then pcall(MovAny.ResetAll,MovAny,_G[a.name],a.new,true)end
   MovAny.frameOptions[a.name]=a.old
   if a.old then pcall(MovAny.SyncFrame,MovAny,a.name)end
  end
  return false,'MoveAnything could not apply the layout: '..tostring(err)
 end
 if N then
  for name,frame in pairs(S.legacyLayoutFrames or{})do
   local m=S.moves[name]
   local old=N.Get(name)
   local opt=MovAny and MovAny.frameOptions and MovAny.frameOptions[name]
   if opt and(N.LegacyOwns(name)or m and m.ma)and(not old or m)then
    local x,y=frame:GetCenter()
    local px,py=UIParent:GetCenter()
    local effective=frame:GetEffectiveScale()
    if m or(x and px)then
     local value=clone(old or{})
     value.x=m and(m.x+m.dx)/uiScale()or x*effective/uiScale()-px
     value.y=m and(m.y+m.dy)/uiScale()or y*effective/uiScale()-py
     value.scale=m and m.scale*m.factor or frame:GetScale()
     value.alpha=tonumber(opt.alpha)or(not opt.hidden and frame:GetAlpha())or nil
     value.hidden=not not opt.hidden
     N.Set(name,value)
    end
   end
  end
  for name,m in pairs(S.moves)do
   if not m.ma then
    local value=clone(N.Get(name)or {})
    if m.dx~=0 or m.dy~=0 or m.factor~=1 then
     local preview=m.liveGeometry and m.previewValue
     if preview and preview.parentOffsetX and not preview.x then
      value.parentOffsetX,value.parentOffsetY=preview.parentOffsetX,preview.parentOffsetY
      value.x,value.y,value.targetOffsetX,value.targetOffsetY=nil,nil,nil,nil
     else
      value.x,value.y=(m.x+m.dx)/uiScale(),(m.y+m.dy)/uiScale()
     end
     value.scale=m.scale*m.factor
    end
    if m.attachmentChanged or value.attachment and m.hasGeometry then
     local preview=m.previewValue
     value.attachment=clone(preview.attachment)
     value.x,value.y=preview.x,preview.y
    elseif value.attachment and (m.dx~=0 or m.dy~=0)then
     N.UpdateAttachment(value)
    end
    if m.visibilityChanged then value.visibilityRule=m.previewValue.visibilityRule end
    if m.hidden~=nil then value.hidden=m.hidden end
    for _,key in ipairs({'alpha','width','height'})do if m[key]~=nil then value[key]=m[key]end end
    if m.comboPoints then value.comboPoints=N.NormalizeComboPoints(m.comboPoints)end
    if next(value)or m.visibilityChanged or m.comboPoints then N.Set(name,next(value)and value or nil,m.dx~=0 or m.dy~=0)end
   elseif m.comboPoints then
    local value=clone(N.Get(name)or{})
    value.comboPoints=N.NormalizeComboPoints(m.comboPoints)
    N.Set(name,next(value)and value or nil)
   end
  end
 end
 return true
end
local function dragFactor(h,d,dx,dy)
 local change=(dx*d.width-dy*d.height)/math.max(1,d.width*d.width+d.height*d.height)
 return math.max(h.low/d.scale,math.min(h.high/d.scale,1+change))
end
local function cornerOffset(d,factor)
 return d.width*(factor-1)/2,-d.height*(factor-1)/2
end
local function nudge(h,dx,dy)
 if h.capture then h.capture()end
 local ok,message=h.save(dx,dy,1,true)
 if ok==false then
  if message then E.Print(message)end
  return
 end
 h.geometryTouched=true
 S.previewMoved=true
 if h.apply then h.apply()end
 if E.QueueLayoutMoverOrder then E.QueueLayoutMoverOrder()end
 return true
end
local function finishDrag(h)
 local d=h.drag;if not d then return end
 h.drag=nil;h:SetScript('OnUpdate',nil)
 if h.nativeMoving then h.target:StopMovingOrSizing();h.nativeMoving=nil end
 h.target.stormLayoutDragging=nil
 if not S.active or InCombatLockdown()then return end
 local x,y=GetCursorPosition();local dx,dy=x-d.x,y-d.y
 local ok,message
 if d.resize then
  if h.reflow then
   h.reflow(dx,dy,d.columns,d.pitch)
  else
   local factor=dragFactor(h,d,dx,dy)
   h.target:SetScale(d.frameScale)
   local ox,oy=0,0
   if h.cornerScale then ox,oy=cornerOffset(d,factor)end
   ok,message=h.save(ox,oy,factor)
  end
 else
  ok,message=h.save(dx,dy,1)
 end
 if ok==false and message then E.Print(message)else S.previewMoved=true end
 if h.apply then h.apply()end
 if E.QueueLayoutMoverOrder then E.QueueLayoutMoverOrder()end
end
local function startDrag(h,resize,keepEditor)
 if not S.active or InCombatLockdown()then return end
 local x,y=GetCursorPosition();local scale=h.scale()
 h.drag={x=x,y=y,resize=resize,scale=scale,frameScale=h.target:GetScale(),width=h.target:GetWidth()*h.target:GetEffectiveScale(),height=h.target:GetHeight()*h.target:GetEffectiveScale()}
 if resize and h.reflow then h.drag.columns,h.drag.pitch=h.gridSize()end
 if h.capture and not resize then h.capture()end
 if E.SelectLayoutMover then E.SelectLayoutMover(h)end
 if S.visibilityMenu and not keepEditor then S.visibilityMenu:Hide()end
 h.target.stormLayoutDragging=true
 h.geometryTouched=true
 if h.liveDrag then
  if h.beginLiveDrag and h.beginLiveDrag()==false then h.drag=nil;h.target.stormLayoutDragging=nil;return end
  local d=h.drag
  local _,_,_,gx,gy=h.target:GetPoint(1)
  local relative=h.target:GetEffectiveScale()/uiScale()
  d.guideX,d.guideY=(gx or 0)*relative,(gy or 0)*relative
  d.lastX,d.lastY=d.x,d.y
  h:SetScript('OnUpdate',function()
   if InCombatLockdown()then return end
   local cx,cy=GetCursorPosition()
   if d.lastX==cx and d.lastY==cy then return end
   d.lastX,d.lastY=cx,cy
   local dx,dy=cx-d.x,cy-d.y
   local factor=resize and dragFactor(h,d,dx,dy)or 1
   if resize then dx,dy=cornerOffset(d,factor)end
   h.liveDrag(dx,dy,factor)
   h.target:SetScale(d.frameScale*factor)
   local effective=h.target:GetEffectiveScale()
   h.target:ClearAllPoints()
   h.target:SetPoint('CENTER',UIParent,'CENTER',(d.guideX*uiScale()+dx)/effective,(d.guideY*uiScale()+dy)/effective)
  end)
 elseif resize then h:SetScript('OnUpdate',function()
  local d=h.drag;if not d then return end
  local cx,cy=GetCursorPosition()
  if h.reflow then
   if h.reflow(cx-d.x,cy-d.y,d.columns,d.pitch)and h.apply then h.apply()end
  else
   local f=dragFactor(h,d,cx-d.x,cy-d.y)
   h.target:SetScale(d.frameScale*f)
  end
 end)else h.target:SetMovable(true);h.target:StartMoving();h.nativeMoving=true end
end
local function add(target,label,scale,save,apply,low,high,cosmetic,module,independent)
 if not target then return end
 local h=handles[target]
 if not h then
  h=CreateFrame('Frame',nil,independent and UIParent or target);handles[target]=h;h.target=target
  h:SetAllPoints(target);h:SetFrameLevel(target:GetFrameLevel()+80)
  if independent then h:SetFrameStrata('DIALOG')end
  h:EnableMouse(true);h:RegisterForDrag('LeftButton');h:SetBackdrop({edgeFile=WHITE,edgeSize=1});h:SetBackdropBorderColor(.35,.8,1,.8)
  h.label=h:CreateFontString(nil,'OVERLAY');E.CPA.Font(h.label,10,'OUTLINE');h.label:SetPoint('BOTTOM',h,'TOP',0,3)
  h.grip=CreateFrame('Button',nil,h);h.grip:SetSize(12,12);h.grip:SetPoint('BOTTOMRIGHT',h,'BOTTOMRIGHT',0,0)
  h.grip:EnableMouse(true)
  local t=h.grip:CreateTexture(nil,'OVERLAY');t:SetAllPoints(h.grip);t:SetTexture([[Interface\ChatFrame\UI-ChatIM-SizeGrabber-Up]])
  h.grip.art=t
  h.grip:RegisterForDrag('LeftButton');h.grip:SetScript('OnDragStart',function()startDrag(h,true)end);h.grip:SetScript('OnDragStop',function()finishDrag(h)end)
  h:SetScript('OnDragStart',function()startDrag(h,false)end);h:SetScript('OnDragStop',function()finishDrag(h)end)
  if h.EnableMouseWheel then
   h:EnableMouseWheel(true)
   h:SetScript('OnMouseWheel',function(_,delta)
    if delta==0 or h.drag or InCombatLockdown()or not S.active then return end
    local current=h.scale()
    local value=math.max(h.low,math.min(h.high,current+(delta>0 and .05 or -.05)))
    if value==current then return end
    local ok=h.save(0,0,value/current)
    if ok~=false then
     S.previewMoved=true
     if h.apply then h.apply()end
     local menu=S.visibilityMenu
     if menu and menu.owner==h and menu:IsShown()and h.getOption then
      local box=menu.inputs.scale.box
      local scale=h.getOption('scale')
      if scale and (not box.HasFocus or not box:HasFocus())then box:SetText(tostring(math.floor(scale+.5)))end
      if scale and h.backpackSlider and menu.backpackScale then menu.backpackScale:SetValue(scale)end
     end
    end
   end)
  end
 end
 h.scale,h.save,h.apply,h.low,h.high=scale,save,apply,low or .25,high or 2
 h.nudge=nudge
 -- Only dim standalone samples. Live Blizzard frames and borrowed bag buttons stay untouched.
 if module=='nearby'or module=='combatMeter'or module=='displays'or module=='questing'or module=='itemrack'or module=='auras'or module=='nameplates'then
  h.previewFrame=target
 end
 h.label:SetText(label);h.module=module
 if E.TrackLayoutMover then E.TrackLayoutMover(h,h.label,module)end
 if E.PaintMover then E.PaintMover(h,h.label,module)end
 h:Show();if cosmetic then h.grip:Hide()else h.grip:Show()end
 if not h.session then
  h.points={};for i=1,target:GetNumPoints()do h.points[i]={target:GetPoint(i)}end;h.originalScale=target:GetScale();h.session=true
 end
 return h
end
function S.ClearHandles()
 local combat=InCombatLockdown();S.deferredHandleRestore=combat or nil
 if S.visibilityMenu then S.visibilityMenu:Hide();S.visibilityMenu.owner=nil end
 for _,h in pairs(handles)do
  if h.session then
   if h.drag then
    h.drag=nil;h:SetScript('OnUpdate',nil);h.target.stormLayoutDragging=nil
    local move=h.nativeName and S.moves[h.nativeName]
    if move then move.needsReplay=true end
    for _,name in ipairs(h.nativeDragNames or {})do
     if S.moves[name]then S.moves[name].needsReplay=true end
    end
   end
   if h:IsShown()then h:Hide()end
   if not combat then
    if h.nativeMoving then h.target:StopMovingOrSizing();h.nativeMoving=nil end
    if h.geometryTouched then
     h.target:ClearAllPoints();for _,p in ipairs(h.points)do h.target:SetPoint(unpack(p))end;h.target:SetScale(h.originalScale)
     h.target.anchorScale=nil;h.target.setupScale=1
    end
    h.session=nil;h.geometryTouched=nil;h.restore=nil;h.appliedDraft=nil
   end
  end
 end
end
local nativeGuides={}
local nativeUnits={{'PlayerFrame','Player frame'},{'TargetFrame','Target frame'},{'TargetFrameToT','Target of target'}}
local nativeExtras={{'FocusFrame','Focus'},{'FocusFrameToT','Target of focus'},{'PetFrame','Pet'},
 {'WatchFrame','Quest tracker'},{'ChatFrame1','Main chat'},{'CastingBarFrame','Blizzard cast bar'},
 {'WorldMapFrame','World map'},{'DurabilityFrame','Durability'},{'UIErrorsFrame','Error text'},
 {'BankFrame','Bank'},{'QuestTimerFrame','Quest timer'},
 {'TotemFrame','Totems'},{'RuneFrame','Runes'},
 {'VehicleSeatIndicator','Vehicle seats'}}
local partyFrames={}
local lootRolls={}
for i=1,4 do
 local entry={'GroupLootFrame'..i,'Loot roll '..i}
 lootRolls[#lootRolls+1]=entry;nativeExtras[#nativeExtras+1]=entry
end
for i=1,4 do
 partyFrames[#partyFrames+1]={'PartyMemberFrame'..i,'Party member '..i}
 partyFrames[#partyFrames+1]={'PartyMemberFrame'..i..'PetFrame','Party pet '..i}
end
for i=1,3 do nativeExtras[#nativeExtras+1]={'MirrorTimer'..i,'Breath / environmental timer '..i}end
local function placeGuide(name,frame,dx,dy,factor)
 if not(frame and E.FrameRectInUI)then return end
 local l,r,b,t=E.FrameRectInUI(frame)
 local cx,cy=UIParent:GetCenter()
 if not(cx and cy)then return end
 local guide=nativeGuides[name]
 local x,y,w,h
 local m=S.moves[name]
 if usesMapSample(name)then
  local scale
  x,y,w,h,scale=mapSample()
  if m and m.liveGeometry then x,y,scale=(m.x+m.dx)/uiScale(),(m.y+m.dy)/uiScale(),m.scale*m.factor end
  w,h=w*scale,h*scale
 elseif l then x,y,w,h=(l+r)/2-cx,(b+t)/2-cy,r-l,t-b
 else
  local relative=frame:GetEffectiveScale()/uiScale()
  x,y=nativeOffset(name,frame,cx,cy)
  w,h=frame:GetWidth()*relative,frame:GetHeight()*relative
 end
 if not guide then
  guide=CreateFrame('Frame',nil,UIParent);nativeGuides[name]=guide
  guide:SetFrameStrata('DIALOG');guide:SetClampedToScreen(true)
 end
 if name==backpackAnchor and N.BackpackGuideSize then
  local width,height=N.BackpackGuideSize()
  local scale=frame:GetEffectiveScale()/uiScale()
  width,height=width*scale,height*scale
  x,y=x+(w-width)/2,y+(height-h)/2
  w,h=width,height
 end
 x=x+(dx or 0)/uiScale();y=y+(dy or 0)/uiScale()
 if m and m.width and frame:GetWidth()>0 then w=w*m.width/frame:GetWidth()end
 if m and m.height and frame:GetHeight()>0 then h=h*m.height/frame:GetHeight()end
 guide:SetSize(math.max(64,w),math.max(22,h));guide:SetScale(factor);guide:ClearAllPoints()
 guide:SetPoint('CENTER',UIParent,'CENTER',x/factor,y/factor);guide:Show()
 return guide
end
local function refreshAttachedGuides(owner)
 if not (N and N.AttachedTo)then return end
 for name,guide in pairs(nativeGuides)do
  if guide:IsShown()and name~=owner then
   local parent,visited=N.AttachedTo(name),{}
   while type(parent)=='string'and not visited[parent]do
    if parent==owner then placeGuide(name,nativeFrame(name),nil,nil,1);break end
    visited[parent]=true;parent=N.AttachedTo(parent)
   end
  end
 end
end
local function paintVisibility(h,hidden)
 h.layoutHidden=hidden
 h.label:SetText(hidden and(h.visibilityLabel..' (hidden)')or h.visibilityLabel)
 if E.PaintMover then E.PaintMover(h,h.label,h.module,hidden)
 elseif hidden then h:SetBackdropBorderColor(1,.67,.27,.95)
 else h:SetBackdropBorderColor(.35,.8,1,.8)end
end
local function toggleGuide(h)
 if not S.active or not h or not h.setHidden or h.drag or InCombatLockdown()then return end
 local hidden=not h.layoutHidden
 local ok,message=h.setHidden(hidden)
 if ok==false then if message then E.Print(message)end;return end
 paintVisibility(h,hidden)
 S.previewMoved=true
 if h.apply then h.apply()end
 return true
end
local moverNumbers={{'scale','Scale (%)'},{'alpha','Opacity (%)'},{'width','Width'},{'height','Height'},
 {'tileGap','Member spacing'},{'groupGap','Group spacing'},
 {'iconSize','Icon size'},{'columns','Items per line'},{'limit','Maximum icons'},{'gap','Icon spacing'},
 {'meterSpacing','Meter spacing'},{'segmentSpacing','Segment spacing'},{'pillGap','Pill gap (px)'},
 {'barSpacing','Bar spacing'},{'shieldSpacing','Shield spacing'},{'backdrop','Backdrop (%)'}}
local moverToggles={{'stacks','Show stack counts'},{'borderless','Hide border'},
 {'showCastIcon','Show spell icon'},{'contextCastColors','Color by spell type'},{'showCastSpark','Moving spark'},{'showLagSpark','Lag spark'},
 {'minimalTimeline','Minimal timeline'},{'timelineUpwards','Grow timeline upwards'},
 {'myBuffs','My major buffs'},{'timelineBackground','Timeline background'}}
local function backpackSlider(menu)
 if menu.backpackScale then return menu.backpackScale end
 local W,controls=E.ConfigWidgets,E.UIControls
 local slider=controls.Slider(menu);menu.backpackScale=slider
 slider:SetSize(112,18)
 slider:SetMinMaxValues(50,150);slider:SetValueStep(1)
 slider.label=W.text(menu,'Bag scale',12,0,10,170)
 slider.edit=W.editBox(menu,42,21)
 slider.unit=W.text(menu,'%',0,0,9,12)
 slider.unit:ClearAllPoints();slider.unit:SetPoint('LEFT',slider.edit,'RIGHT',3,0)
 local function restore()
  local owner=menu.owner
  if not owner or not owner.backpackSlider then return end
  local value=owner.getOption('scale')
  slider:SetValue(value);slider.edit:SetText(tostring(value))
 end
 local function commit(value)
  local owner=menu.owner
  if not owner or not owner.backpackSlider or InCombatLockdown()or not S.active then return false end
  owner.setOption('scale',math.max(50,math.min(150,math.floor(value+.5))))
  S.previewMoved=true;owner.apply()
  restore()
 end
 slider:SetScript('OnValueChanged',function(_,value)
  slider.edit:SetText(tostring(math.floor(value+.5)))
 end)
 controls.BindSliderRelease(slider,function()end,function(self,apply)
  if apply then commit(self:GetValue())else restore()end
 end)
 controls.BindNumber(slider.edit,commit,restore)
 if W.tip then W.tip(slider,'Release to resize Bags in this layout draft. Lock layout saves it.')end
 return slider
end

local function showVisibilityMenu(h)
 if not(h.setHidden or h.setOption)or not E.ConfigWidgets then return end
 if E.SelectLayoutMover then E.SelectLayoutMover(h)end
 local menu=S.visibilityMenu
 if not menu then
  menu=CreateFrame('Frame','StormUIArrangeFrameOptions',UIParent);S.visibilityMenu=menu
  menu:SetSize(155,37);menu:SetFrameStrata('FULLSCREEN_DIALOG');menu:SetClampedToScreen(true)
  E.CPA.SetArrangementPanelAppearance(menu)
  E.CPA.ConfigureArrangementPanel(menu)
  menu.title=E.ConfigWidgets.text(menu,'',12,-5,10)
  menu.title:SetHeight(23);menu.title:SetJustifyV('MIDDLE')
  if menu.title.SetWordWrap then menu.title:SetWordWrap(false)end
  menu.toggle=E.ConfigWidgets.button(menu,'',132,function()
   local owner=menu.owner
   if toggleGuide(owner)then showVisibilityMenu(owner)end
  end)
  menu.move=E.ConfigWidgets.button(menu,'Drag to move',162,function()end)
  menu.move:RegisterForDrag('LeftButton')
  menu.move:SetScript('OnDragStart',function(self)
   self.mover=menu.owner
   if self.mover then startDrag(self.mover,false,true)end
  end)
  menu.move:SetScript('OnDragStop',function(self)
   local mover=self.mover;self.mover=nil
   if mover then finishDrag(mover)end
  end)
  menu.inputs={}
  for _,row in ipairs(moverNumbers)do
   local key=row[1]
   local label=E.ConfigWidgets.text(menu,row[2],12,-5,10,104)
   local box=E.ConfigWidgets.editBox(menu,56,21)
   E.UIControls.BindNumber(box,function(value)
    local owner=menu.owner
    if not owner or not owner.setOption or InCombatLockdown()then return false end
    owner.setOption(key,value)
    S.previewMoved=true
    if owner.apply then owner.apply()end
    if owner and menu.owner==owner then showVisibilityMenu(owner)end
   end,function()if menu.owner then showVisibilityMenu(menu.owner)end end)
   menu.inputs[key]={label=label,box=box}
  end
  menu.choices={}
 for _,spec in ipairs({{'growth','Grow first',{'Right','Left','Up','Down'}},{'wrapRows','New rows',{'Down','Up'}},
  {'wrapColumns','New columns',{'Right','Left'}},
  {'alignment','Last line',{'Start','Center','End'}},
  {'timelineAuras','Auras',{'Both','Buffs','Debuffs'}}})do
   local key,caption,values=spec[1],spec[2],spec[3]
   local choices={}
   for index,value in ipairs(values)do choices[index]={value=index,label=value}end
   local label=E.ConfigWidgets.text(menu,caption,12,0,10,72)
   local drop=E.ConfigWidgets.dropdown(menu,'',105,function(self)
    local owner=menu.owner
    if not owner or not owner.getOption or not E.ResourceChoiceMenu then return end
    E.ResourceChoiceMenu(self,choices,owner.getOption(key),function(value)
     if InCombatLockdown()or not S.active then return end
     owner.setOption(key,value);S.previewMoved=true;owner.apply();showVisibilityMenu(owner)
    end)
   end)
   menu.choices[key]={label=label,button=drop,names=values}
  end
  menu.toggles={}
  for _,spec in ipairs(moverToggles)do
   local key=spec[1]
   menu.toggles[key]=E.ConfigWidgets.checkbox(menu,spec[2],-6,false,function(value)
    local owner=menu.owner
    if InCombatLockdown()or not S.active or not owner then return end
    owner.setOption(key,value);S.previewMoved=true;owner.apply()
    if key=='minimalTimeline'then showVisibilityMenu(owner)end
   end)
  end
  menu.stack=menu.toggles.stacks
  if E.ConfigReturnButton then
   menu.openSettings=E.ConfigReturnButton(menu,function()
    local owner=menu.owner
    if owner then return owner.settingsModule or'general',owner.settingsSection end
   end,132)
  end
  menu:HookScript('OnHide',function()
   menu.owner=nil
   for _,row in pairs(menu.inputs)do row.box:ClearFocus()end
  end)
 end
 menu.owner=h
 if not menu.userPlaced then menu:ClearAllPoints();menu:SetPoint('BOTTOM',h,'TOP',0,17)end
 menu:SetWidth(h.setOption and 206 or 155)
 local y=-33
 if h.resetOptions then
  if not menu.reset then
   menu.reset=E.ConfigWidgets.resetButton(menu,'Reset this bar’s position, scale and size.',function()
    local owner=menu.owner
    if not owner or not owner.resetOptions or not S.active or InCombatLockdown()then return end
    owner.resetOptions();S.previewMoved=true;owner.apply();showVisibilityMenu(owner)
   end)
   menu.reset:SetPoint('RIGHT',menu.close,'LEFT',-3,0)
  end
  menu.reset:Show()
 elseif menu.reset then menu.reset:Hide()end
 menu.title:SetWidth(menu:GetWidth()-42-(h.resetOptions and menu.reset:GetWidth()+3 or 0))
 local label=h.label or h.title
 menu.title:SetText(h.visibilityLabel or (label and label.GetText and label:GetText())or'Frame options')
 if h.setHidden then
  menu.toggle:ClearAllPoints();menu.toggle:SetPoint('TOP',menu,'TOP',0,y)
  menu.toggle:Show();y=y-menu.toggle:GetHeight()-6
 else menu.toggle:Hide()end
 if h.module=='auras'and h.getOption then
  menu.move:ClearAllPoints();menu.move:SetPoint('TOP',menu,'TOP',0,y)
  menu.move:Show();y=y-menu.move:GetHeight()-6
 else menu.move:Hide()end
 for _,spec in ipairs(moverNumbers)do
  local key=spec[1]
  local row=menu.inputs[key]
  local value=not (h.backpackSlider and key=='scale')and h.setOption and h.getOption(key)
  if value then
   if key=='columns'then row.label:SetText(h.backpackSlider and 'Bag width (slots)'or spec[2])end
   if key=='limit'then row.label:SetText(h.timerGroup and 'Max timers'or spec[2])end
   row.box:ClearAllPoints();row.box:SetPoint('TOPRIGHT',menu,'TOPRIGHT',-12,y)
   row.label:ClearAllPoints();row.label:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-3)
   row.box:SetText(string.format('%g',value));row.box:Show();row.label:Show()
   y=y-24
  else row.box:Hide();row.label:Hide()end
 end
 for _,key in ipairs({'growth','wrapRows','wrapColumns','alignment','timelineAuras'})do
  local row=menu.choices[key]
  local value=h.setOption and h.getOption(key)
  if value then
   row.label:ClearAllPoints();row.label:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-5)
   row.button:ClearAllPoints();row.button:SetPoint('TOPRIGHT',menu,'TOPRIGHT',-12,y)
   row.button:SetText(row.names[value]);row.button:Show();row.label:Show();y=y-row.button:GetHeight()-3
  else row.button:Hide();row.label:Hide()end
 end
 for _,spec in ipairs(moverToggles)do
  local key=spec[1]
  local toggle=menu.toggles[key]
  local value=h.setOption and h.getOption(key)
  if h.setOption and value~=nil then
   toggle:ClearAllPoints();toggle:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y)
   toggle.label:ClearAllPoints();toggle.label:SetPoint('LEFT',toggle,'RIGHT',6,0)
   toggle:SetChecked(value);toggle:Show();toggle.label:Show();y=y-24
  else toggle:Hide();toggle.label:Hide()end
 end
 if h.backpackSlider then
  local slider=backpackSlider(menu)
  slider.label:ClearAllPoints();slider.label:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-1)
  slider:ClearAllPoints();slider:SetPoint('TOPLEFT',menu,'TOPLEFT',12,y-16)
  slider.edit:ClearAllPoints();slider.edit:SetPoint('LEFT',slider,'RIGHT',8,-1)
  local value=h.getOption('scale')
  slider:SetValue(value);slider.edit:SetText(tostring(value))
  slider.label:Show();slider.edit:Show();slider.unit:Show();slider:Show();y=y-40
 elseif menu.backpackScale then
  local slider=menu.backpackScale
  slider:Hide();slider.label:Hide();slider.edit:Hide();slider.unit:Hide()
 end
 if menu.openSettings then
  if h.backpackSlider then menu.openSettings:Hide()
  else
   menu.openSettings:ClearAllPoints();menu.openSettings:SetPoint('TOP',menu,'TOP',0,y)
   menu.openSettings:Show();y=y-menu.openSettings:GetHeight()
  end
 end
 menu:SetHeight(-y+8)
 if not menu.userPlaced and h.module=='auras'and h.getOption and E.FrameRectInUI then
  local left,right=E.FrameRectInUI(h)
  local screenLeft=UIParent.GetLeft and UIParent:GetLeft()or 0
  if right and left then
   menu:ClearAllPoints()
   if UIParent:GetWidth()+screenLeft-right>=menu:GetWidth()+8 or right-screenLeft<UIParent:GetWidth()/2 then
    menu:SetPoint('TOPLEFT',h,'TOPRIGHT',8,0)
   else menu:SetPoint('TOPRIGHT',h,'TOPLEFT',-8,0)end
  end
 end
 menu.toggle:SetText((h.layoutHidden and'Show 'or'Hide ')..(h.visibilitySubject or'frame'))
 E.CPA.ShowArrangementPanel(menu,h)
end
function S.CloseMoverMenu(handle)
 local menu=S.visibilityMenu
 if menu and menu.owner==handle then
  menu:Hide()
 end
end
function S.ToggleMoverMenu(handle)
 if InCombatLockdown()then return end
 local menu=S.visibilityMenu
 if menu and menu.owner==handle and menu:IsShown()then S.CloseMoverMenu(handle)
 else showVisibilityMenu(handle)end
end
local function guideVisibility(h,label,hidden,save,open)
 h.visibilityLabel,h.setHidden=label,save
 paintVisibility(h,hidden)
 if save or h.setOption or open then
  h:SetScript('OnMouseUp',function(self,button)
   if self.drag or InCombatLockdown()then return end
   if (button=='LeftButton'or button=='RightButton')and E.SelectLayoutMover then E.SelectLayoutMover(self)end
   if button=='LeftButton'then
    if open then open(self)else showVisibilityMenu(self)end
   elseif button=='RightButton'and toggleGuide(self)and S.visibilityMenu and S.visibilityMenu.owner==self and S.visibilityMenu:IsShown()then showVisibilityMenu(self)end
  end)
 end
end
local attachPartyGroup
local nativeSettings={
 PlayerFrame={'playerframe','Health and power bars'},TargetFrame={'playerframe','Health and power bars'},
 TargetFrameToT={'playerframe','Health and power bars'},FocusFrame={'playerframe'},FocusFrameToT={'playerframe'},PetFrame={'playerframe'},
 MinimapCluster={'minimapControls','minimapLayout'},WorldMapFrame={'interface','map_coordinates'},
 CastingBarFrame={'horizontalBars','horizontal_timers'},BankFrame={'bags','unified'},
 [backpackAnchor]={'bags','unified'},
 ChatFrame1={'chat'},UIErrorsFrame={'interface','errors'},
}
local function showNativeBags(hidden)
 if hidden and GetCursorInfo and GetCursorInfo()then return false,'Clear the cursor before hiding the backpack.'end
 if not (OpenBag and CloseBag and IsBagOpen)then return false end
 if hidden then
  local ids={}
  for _,name in ipairs(ContainerFrame1.bags or {})do
   local frame=_G[name]
   if frame and frame:IsShown()then
    local id=frame:GetID()
    if N.IsCarriedBag(id)then ids[#ids+1]=id end
   end
  end
  S.hiddenNativeBags=ids
  for _,id in ipairs(ids)do CloseBag(id)end
 else
  local ids=S.hiddenNativeBags or {};S.hiddenNativeBags=nil
  for _,id in ipairs(ids)do if not IsBagOpen(id)then OpenBag(id)end end
 end
 return true
end
local function attachRangeGuide(guide)
 local range=E.PlayerFrame and E.PlayerFrame.TargetRange
 if not range or not E.ModuleEnabled('playerframe')then return end
 local cfg=E.Settings('playerframe')
 if not cfg.targetRange then return end
 local host=guide.rangeHost
 if not host then
  host=CreateFrame('Frame',nil,guide);guide.rangeHost=host
  host:SetPoint('TOPRIGHT',guide,'TOPRIGHT');host:SetSize(232,100)
  host:EnableMouse(false)
 end
 host:SetScale(guide:GetWidth()/232)
 host:SetFrameLevel(guide:GetFrameLevel()+100)
 range.SetEditing(true)
 local function refresh()
  if host.rangeBadge then host.rangeBadge.stormReanchor=true end
  return range.Preview(host,cfg)
 end
 local badge=refresh()
 local function save(dx,dy,factor)
  range.Move(cfg,dx,dy,factor,host:GetEffectiveScale())
 end
 local h=add(badge,'Target range',function()return (cfg.targetRangeSize or 25)/25 end,
  save,refresh,20/25,44/25,false,'playerframe')
 h.settingsModule,h.settingsSection='playerframe','target_range'
 h.label:ClearAllPoints();h.label:SetPoint('LEFT',h,'RIGHT',6,0)
 h.getOption=function(key)if key=='scale'then return h.scale()*100 end end
 h.setOption=function(key,value)if key=='scale'then save(0,0,value/(100*h.scale()))end end
 h.resetOptions=function()cfg.targetRangeX,cfg.targetRangeY,cfg.targetRangeSize=0,0,25 end
 guideVisibility(h,'Target range',false,nil)
end
function S.CanEditTargetCombo(h)
 return h and h.nativeName=='TargetFrame'and N and N.UpdateComboSample and ComboFrame and not N.LegacyOwns('ComboFrame')
end
function S.MoverComboPoints()
 local move=S.moves.TargetFrame
 local saved=N.Get('TargetFrame')
 return move and move.comboPoints or N.NormalizeComboPoints(type(saved)=='table'and saved.comboPoints)or{}
end
local function refreshComboSample()
 local guide=nativeGuides.TargetFrame
 if not (guide and N and N.SetComboSampleEditing)then return end
 local selected=E.GetSelectedLayoutMover and E.GetSelectedLayoutMover()
 if S.layoutEditing and S.CanEditTargetCombo(selected)and guide:IsShown()and not InCombatLockdown()then
  N.UpdateComboSample(guide,TargetFrame,S.MoverComboPoints())
  N.SetComboSampleEditing(true)
 else
  if guide.comboSample then guide.comboSample.host:Hide()end
  N.SetComboSampleEditing(false)
 end
end
local function attachNativeGuide(name,label)
 local frame=nativeFrame(name)
 if not frame then return end
 local move=S.moves[name]
 local ghost=move and not move.liveGeometry and move
 local guide=placeGuide(name,frame,ghost and ghost.dx,ghost and ghost.dy,ghost and ghost.factor or 1)
 if not guide then return end
 local module='interface'
 local loot=name:match('^GroupLootFrame[1-4]$')
 if name:match('^PartyMemberFrame')then module='party'
 elseif name:match('^PlayerFrame')or name:match('^TargetFrame')or name:match('^FocusFrame')or name=='PetFrame'then module='playerframe'
 elseif name=='MinimapCluster'or name=='WorldMapFrame'or name==minimapHeader then module='minimap'
 elseif name=='BankFrame'or name==backpackAnchor then module='bags'
 elseif name=='CastingBarFrame'then module='resources'
 elseif loot then module='displays'end
 local function currentScale()
  local m=S.moves[name]
  if m then return m.scale*m.factor end
  if usesMapSample(name)then return select(5,mapSample())end
  return frame:GetScale()
 end
 local h=add(guide,label,currentScale,
  function(dx,dy,f)return S.StageNative(name,dx,dy,f)end,
  function()
   local m=S.moves[name]
   if m and (not m.ma or m.liveGeometry or m.dx~=0 or m.dy~=0 or m.factor~=1 or m.alpha~=nil or m.comboPoints)then
    previewNative(name,m.dx,m.dy,m.factor)
    if N then N.Apply();if settleNativePreview(name)then N.Apply()end end
   end
   attachNativeGuide(name,label)
   refreshAttachedGuides(name)
   if loot then for _,entry in ipairs(lootRolls)do if name~=entry[1]then attachNativeGuide(entry[1],entry[2])end end end
   if module=='party'and S.layoutOverview then attachPartyGroup()end
  end,name==backpackAnchor and .5 or .25,name==backpackAnchor and 1.5 or 2,
  name==backpackAnchor or not nativeCanScale(name),module)
 h.nativeName=name
 h.layoutFrame=not usesMapSample(name)and name~=backpackAnchor and frame or nil
 if name==minimapHeader then h:SetFrameLevel(guide:GetFrameLevel()+100)end
 local destination=nativeSettings[name]
 h.settingsModule=destination and destination[1]
 h.settingsSection=destination and destination[2]
 h.beginLiveDrag=function()return S.StageNative(name,0,0,1)end
 h.cornerScale=true
 h.liveDrag=function(dx,dy,factor)
  local m=S.moves[name]
  previewNative(name,m.dx+dx,m.dy+dy,m.factor*factor,true)
  if N then N.Apply()end
  refreshAttachedGuides(name)
 end
 local legacy=not N or N.LegacyOwns(name)
 if N and legacy and S.globalLayout then
  S.legacyLayoutFrames=S.legacyLayoutFrames or{}
  S.legacyLayoutFrames[name]=frame
 end
 local current=legacy and MovAny.frameOptions[name]or N and N.Get(name)
 local hidden=move and move.hidden
 if hidden==nil then hidden=current and not current.disabled and current.hidden end
 local save=not(legacy and MovAny.NoHide and MovAny.NoHide[name])and function(value)return S.StageNativeVisibility(name,value)end or nil
 if name==backpackAnchor then
  h.backpackSlider=true;h.visibilitySubject='bags'
  hidden=S.hiddenNativeBags~=nil;save=showNativeBags
 end
 h.nativeResize=not legacy and name=='UIErrorsFrame'
 h.getOption=function(key)
  if name==minimapHeader then return end
  if name==backpackAnchor then if key=='scale'then return currentScale()*100 end;return end
  local m=S.moves[name]or{}
  if key=='scale'and nativeCanScale(name)then return currentScale()*100 end
  if key=='alpha'and not(legacy and MovAny.NoAlpha and MovAny.NoAlpha[name])then
   local alpha=not legacy and N.UnmaskedAlpha and N.UnmaskedAlpha(name)
   return (m.alpha or current and current.alpha or alpha or frame:GetAlpha())*100
  end
  if not h.nativeResize or (key~='width'and key~='height')then return end
  return m[key]or(key=='width'and frame:GetWidth()or frame:GetHeight())
 end
 h.setOption=function(key,value)
  if name==minimapHeader then return end
  if key=='scale' and nativeCanScale(name)then
   S.StageNative(name,0,0,math.max(25,math.min(200,value))/h.getOption(key))
  elseif key~='scale'and S.StageNative(name,0,0,1)then
   S.moves[name][key]=key=='alpha'and math.max(0,math.min(100,value))/100 or math.max(16,math.min(1500,value))
  end
 end
 guideVisibility(h,label,hidden,save)
 if name=='TargetFrame'then attachRangeGuide(guide);refreshComboSample()end
 return true
end
attachPartyGroup=function()
 local l,r,t
 local names,parents={},{}
 local hidden=true
 local scaleName
 for _,entry in ipairs(partyFrames)do
  local name=entry[1]
  local frame=nativeFrame(name)
  if frame then
   names[#names+1]=name
   parents[frame]=true
   if not scaleName and nativeCanScale(name)then scaleName=name end
   local move=S.moves[name]
   local current=N and not N.LegacyOwns(name)and N.Get(name)or MovAny and MovAny.frameOptions[name]
   local isHidden=move and move.hidden
   if isHidden==nil then isHidden=current and not current.disabled and current.hidden end
   hidden=hidden and isHidden==true
   local left,right,_,top=E.FrameRectInUI(frame)
   if left then l=math.min(l or left,left);r=math.max(r or right,right);t=math.max(t or top,top)end
  end
 end
 if #names==0 then return end
 local cx,cy=UIParent:GetCenter()
 if not cx then return end
 local group=nativeGuides.PartyGroup
 if not group then
  group=CreateFrame('Frame',nil,UIParent);group:SetFrameStrata('DIALOG');group:SetClampedToScreen(true)
  nativeGuides.PartyGroup=group
 end
 local width=l and math.max(100,math.min(220,r-l))or 140
 group:SetSize(width,18);group:ClearAllPoints()
 group:SetPoint('CENTER',UIParent,'CENTER',l and (l+r)/2-cx or -cx+100,t and t-cy+14 or cy-180);group:Show()
 local function scale()
  local move=scaleName and S.moves[scaleName]
  return move and move.scale*move.factor or scaleName and _G[scaleName]:GetScale()or 1
 end
 local function stage(dx,dy,factor)
  local gx,gy=group:GetCenter()
  local pivotX,pivotY=((gx or cx)-cx)*uiScale(),((gy or cy)-cy)*uiScale()
  for _,name in ipairs(names)do S.StageNative(name,0,0,1)end
  for _,name in ipairs(names)do
   local move=S.moves[name]
   if move then
    local x,y=move.x+move.dx,move.y+move.dy
    local inherited=parents[move.frame:GetParent()]
    S.StageNative(name,dx+(x-pivotX)*(factor-1),dy+(y-pivotY)*(factor-1),inherited and 1 or factor)
   end
  end
  return true
 end
 local h=add(group,'Party group',scale,stage,function()
  for _,name in ipairs(names)do local m=S.moves[name];if m then previewNative(name,m.dx,m.dy,m.factor)end end
  if N then
   N.Apply()
   local attachedChanged
   for _,name in ipairs(names)do if settleNativePreview(name)then attachedChanged=true end end
   if attachedChanged then N.Apply()end
  end
  for _,entry in ipairs(partyFrames)do attachNativeGuide(entry[1],entry[2])end
  for _,name in ipairs(names)do refreshAttachedGuides(name)end
  attachPartyGroup()
 end,nil,nil,true,'party')
 h.nativeDragNames=names
 h.visibilitySubject='group'
 h.getOption=function(key)if key=='scale'and scaleName then return scale()*100 end end
 h.setOption=function(key,value)
  if key=='scale'and scaleName then stage(0,0,math.max(25,math.min(200,value))/(scale()*100))end
 end
 guideVisibility(h,'Party group',hidden,function(value)
  local changed=false
  for _,name in ipairs(names)do
   if S.StageNativeVisibility(name,value)then changed=true end
  end
  return changed
 end)
 h.beginLiveDrag=function()
  for _,name in ipairs(names)do S.StageNative(name,0,0,1)end
  return true
 end
 h.liveDrag=function(dx,dy)
  for _,name in ipairs(names)do local m=S.moves[name];if m then previewNative(name,m.dx+dx,m.dy+dy,m.factor,true)end end
  if N then N.Apply()end
  for _,entry in ipairs(partyFrames)do
   if nativeGuides[entry[1]] then placeGuide(entry[1],_G[entry[1]],nil,nil,1)end
  end
  for _,name in ipairs(names)do refreshAttachedGuides(name)end
 end
 return true
end
local function attachMinimap(native)
 local map=E.Interface and E.Interface.Minimap
 local settings=map and map.LayoutSettings and map.LayoutSettings()
 if native then if not settings then return attachNativeGuide('MinimapCluster','Minimap group')end;return end
 if not settings then return end
 local guide=placeGuide('StormUIMinimap',Minimap,nil,nil,1)
 if not guide then return end
 local startX,startY,startScale
 local h=add(guide,'Minimap',function()return settings.scale end,function(dx,dy,f)
  local effective=startScale or Minimap:GetEffectiveScale()
  settings.x=(settings.x+dx/effective)/f;settings.y=(settings.y+dy/effective)/f
  settings.scale=math.max(1,math.min(4,settings.scale*f))
 end,function()
  if startScale and N then N.SetPreview('Minimap',nil);N.Apply()end
  map.ApplySettings();attachMinimap()
 end,1,4,nil,'minimap')
 h.settingsModule,h.settingsSection='minimapControls','minimapLayout'
 if N then
  h.cornerScale=true
  h.beginLiveDrag=function()
   local _,_,_,x,y=guide:GetPoint(1)
   startX,startY,startScale=x or 0,y or 0,Minimap:GetEffectiveScale()
   return true
  end
  local value={}
  h.liveDrag=function(dx,dy,factor)
   value.x,value.y=startX+dx/uiScale(),startY+dy/uiScale()
   value.scale=settings.scale*factor
   N.SetPreview('Minimap',value);N.Apply()
  end
 end
 h.getOption=function(key)
  if key=='scale'then return settings.scale*100 end
  if key=='alpha'then return (settings.alpha or Minimap:GetAlpha())*100 end
 end
 h.setOption=function(key,value)
  if key=='scale'then settings.scale=math.max(1,math.min(4,value/100))
  elseif key=='alpha'then settings.alpha=math.max(0,math.min(100,value))/100 end
 end
 guideVisibility(h,'Minimap',settings.hidden,function(value)settings.hidden=value;return true end)
 return true
end
local function attachDisplayFeeds()
 local M=E.TextDisplays
 local settings=E.Settings('displays')
 for _,key in ipairs({'loot','incoming','outgoing','ready'})do
  local feed=M.feeds[key]
  if feed and feed.root and M.preview[feed.group]==math.huge then
   local count=0
   for _,row in ipairs(feed.rows)do if row.sample and row.started then count=count+1 end end
   if count>0 then
    local d=settings[feed.group]
    local x,y=key=='loot'and'x'or key..'X',key=='loot'and'y'or key..'Y'
    local label=key=='loot'and'Loot & Progress'or key=='ready'and'Ready notices'or(key:gsub('^%l',string.upper)..' combat text')
    feed.root:SetHeight(feed.step*count);feed.root:SetClampedToScreen(true)
    local h=add(feed.root,label,function()return d.scale/100 end,function(dx,dy,f)
     d[x]=math.floor(d[x]+dx/uiScale()+.5);d[y]=math.floor(d[y]+dy/uiScale()+.5)
     d.scale=math.max(50,math.min(175,math.floor(d.scale*f+.5)))
    end,function()M.ApplySettings();attachDisplayFeeds()end,.5,1.75,nil,'displays')
    h.settingsModule,h.settingsSection='displays',key=='loot'and'loot_progress'or nil
    if key=='loot'then
     h.getOption=function(option)
      if option=='scale'then return d.scale end
      if option=='backdrop'then return d.backdrop end
     end
     h.setOption=function(option,value)
      if option=='scale'then d.scale=math.max(50,math.min(175,value))
      elseif option=='backdrop'then d.backdrop=math.max(0,math.min(85,value))end
     end
    end
    guideVisibility(h,label,M.FeedHidden(feed),function(hidden)M.SetFeedHidden(feed,hidden)end)
   end
  end
 end
 if M.Rolls and M.Rolls.enabled and M.preview.loot==math.huge then
  local d=settings.loot
  local p=M.Rolls.Preview(true)
  local h=add(p,'Loot rolls',function()return (d.rollScale or 100)/100 end,function(dx,dy,f)
   if dx~=0 or dy~=0 then
    d.rollPlaced=true
    d.rollX=math.floor(p.baseX+dx/uiScale()+.5);d.rollY=math.floor(p.baseY+dy/uiScale()+.5)
   end
   d.rollScale=math.max(50,math.min(150,math.floor((d.rollScale or 100)*f+.5)))
  end,function()M.Rolls.Preview(true)end,.5,1.5,nil,'displays')
  h.settingsModule,h.settingsSection='displays','loot_progress'
  h.getOption=function(key)if key=='scale'then return d.rollScale or 100 end end
  h.setOption=function(key,value)if key=='scale'then d.rollScale=math.max(50,math.min(150,value))end end
  h.resetOptions=function()d.rollPlaced=false;d.rollScale=100;M.Rolls.Preview(true)end
 end
end
local function attachQuestBanner()
 local B=E.ProgressBanners
 local target=B and B.PreviewQuest(true)
 if not target then return end
 local cfg=E.Settings('questing')
 local label='Quest completion banner'
 local limits=B.QuestSizeLimits
 local function layout()
  if type(cfg.completionBannerLayout)~='table'then cfg.completionBannerLayout={}end
  return cfg.completionBannerLayout
 end
 local function scale()return target:GetScale()end
 local function setSize(key,value)
  local range=limits[key]
  layout()[key]=math.max(range[1],math.min(range[2],math.floor(value+.5)))
 end
 local x,y
 local h=add(target,label,scale,function(dx,dy,factor)
  if dx~=0 or dy~=0 then
   local d=layout()
   d.x=math.floor(x+dx/uiScale()+.5);d.y=math.floor(y+dy/uiScale()+.5)
  end
  if factor~=1 then setSize('scale',scale()*factor*100)end
 end,function()B.PreviewQuest(true)end,limits.scale[1]/100,limits.scale[2]/100,nil,'questing')
 h.capture=function()
  local _,_,_,px,py=target:GetPoint(1)
  x,y=px*scale(),py*scale()
 end
 h.settingsModule,h.settingsSection='questing','quest_context'
 h.getOption=function(key)
  if key=='scale'then return scale()*100 end
  if key=='width'then return target:GetWidth()end
  if key=='height'then return target:GetHeight()end
 end
 h.setOption=function(key,value)if limits[key]then setSize(key,value)end end
 h.resetOptions=function()cfg.completionBannerLayout=nil end
 guideVisibility(h,label,cfg.completionNotice==false,function(hidden)cfg.completionNotice=not hidden end)
 return true
end

function S.AttachUnifiedBag()
 if not S.layoutEditing or not S.editingBags then return end
 local U=E.Bags and E.Bags.Unified
 if not U or not U.ArrangeOutline then return end
 local frame=U.ArrangeOutline()
 local cfg=E.Settings('bags').unified
 local x,y
 local h=add(frame,'Backpack',function()return (cfg.scale or 100)/100 end,function(dx,dy,f)
  if f~=1 then cfg.scale=math.max(50,math.min(150,math.floor((cfg.scale or 100)*f+.5)))
  elseif x and y and (dx~=0 or dy~=0)then cfg.position={x=x+dx/uiScale(),y=y+dy/uiScale()}end
 end,U.ArrangeOutline,.5,1.5,nil,'bags',true)
 h.settingsModule,h.settingsSection='bags','unified'
 h.backpackSlider=true
 h.grip:ClearAllPoints();h.grip:SetPoint('BOTTOMLEFT',h,'BOTTOMLEFT')
 h.grip.art:SetTexCoord(1,0,0,1)
 h.capture=function()
  local relative=frame:GetEffectiveScale()/uiScale()
  x,y=frame:GetRight()*relative-UIParent:GetRight(),frame:GetBottom()*relative-UIParent:GetBottom()
 end
 h.gridSize=function()return frame.columns,40*frame:GetEffectiveScale()end
 h.reflow=function(dx,_,columns,pitch)
  local value=math.max(4,math.min(18,columns+math.floor(-dx/pitch+.5)))
  if value==((cfg.columns or 3)>=4 and cfg.columns or frame.columns)then return false end
  cfg.columns=value;return true
 end
 h.getOption=function(key)
  if key=='scale'then return cfg.scale or 100 end
  if key=='columns'then return (cfg.columns or 3)>=4 and cfg.columns or frame.columns end
 end
 h.setOption=function(key,value)
  if key=='scale'then cfg.scale=math.max(50,math.min(150,math.floor(value+.5)))
  elseif key=='columns'then cfg.columns=math.max(4,math.min(18,math.floor(value+.5)))end
 end
 h.visibilitySubject='backpack'
 guideVisibility(h,'Backpack',false,nil)
end
local function attachCombatMeter()
 local loader=E.CombatMeterLoader
 if not(loader and loader.PaintPreview)then return false end
 local profile=E.Profiles.SetupValues()
 local cfg=loader.SeedSettings(profile.combatMeter or {})
 profile.combatMeter=cfg
 local frame=S.combatMeterSample or loader.MakeView(UIParent)
 S.combatMeterSample=frame
 frame:SetFrameStrata('DIALOG');frame:SetClampedToScreen(true)
 if E.CombatMeter then E.CombatMeter.SetEditing(true)end
 local function refresh()
  loader.Anchor(frame,cfg,true)
  loader.PaintPreview(frame,cfg,true,profile.playerframe and profile.playerframe.unitBarTexture)
 end
 refresh()
 local function save(dx,dy,factor)
  cfg.x=math.floor(cfg.x+dx/uiScale()+.5);cfg.y=math.floor(cfg.y+dy/uiScale()+.5)
  cfg.scale=loader.Clamp(math.floor(cfg.scale*factor+.5),loader.minScale,loader.maxScale,loader.defaultScale)
 end
 local h=add(frame,'Combat Meter',function()return cfg.scale/100 end,save,refresh,loader.minScale/100,loader.maxScale/100,nil,'combatMeter')
 h.settingsModule,h.settingsSection='combatMeter','meter_layout'
 h.gridSize=function()return {cfg.width,cfg.rows,cfg.x,cfg.y},frame:GetEffectiveScale()end
 h.reflow=function(dx,dy,initial,pitch)
  local height=cfg.rowHeight+loader.RowGap(cfg)
  local w=loader.Clamp(math.floor(initial[1]+dx/pitch+.5),210,560,278)
  local rows=loader.Clamp(math.floor(initial[2]-dy/(pitch*height)+.5),3,16,8)
  if w==cfg.width and rows==cfg.rows then return false end
  cfg.width,cfg.rows=w,rows
  cfg.x=initial[3]+(w-initial[1])*cfg.scale/200
  cfg.y=initial[4]-(rows-initial[2])*height*cfg.scale/200
  return true
 end
 guideVisibility(h,'Combat Meter',cfg.hidden,function(hidden)cfg.hidden=hidden or false;refresh()end,function()
  if InCombatLockdown()then return end
  loader.ToggleAppearance(frame,cfg,function()S.previewMoved=true;refresh()end,nil,h)
 end)
 return true
end
local function positioned(id,overview)
 local I=E.Interface
 if id=='experience'then
  S.editingXP=I and I.SetSetupXPMover and I.SetSetupXPMover(true)
  return S.editingXP
 elseif id=='actionbars'then
  S.editingActions=I and I.SetAllActionMovers and I.SetAllActionMovers(true)
  return S.editingActions
 elseif id=='bags'then
  local U=E.Bags and E.Bags.Unified
  if not U or not U.ArrangeOutline then return false end
  if U.open then
   if GetCursorInfo and GetCursorInfo()then return false,'Clear the cursor before arranging bags.'end
   S.restoreUnifiedBag=true;U.Close()
  end
  S.editingBags=true
  S.AttachUnifiedBag()
  return true
 elseif id=='combatText'and E.CombatTextLoader then
  local ok,message=E.CombatTextLoader.Unlock(true,not overview)
  S.editingCombat=ok
  return ok,message
 elseif id=='nearby'and E.Nearby then
  local cfg=E.Settings('nearby')
  local function refresh() E.Nearby.Preview(true)end
  refresh()
  local function save(dx,dy,factor)
   cfg.x=math.floor((cfg.x or 320)+dx/uiScale()+.5)
   cfg.y=math.floor((cfg.y or 120)+dy/uiScale()+.5)
   cfg.scale=math.min(150,math.max(50,math.floor((cfg.scale or 100)*factor+.5)))
  end
  local h=add(E.Nearby.frame,'Nearby',function()return (cfg.scale or 100)/100 end,save,refresh,.5,1.5,nil,'nearby')
  h.settingsModule='nearby'
  return true
 elseif id=='combatMeter'then
  return attachCombatMeter()
 elseif id=='questing'then
  return attachQuestBanner()
 elseif id=='displays'and E.TextDisplays then
  local M=E.TextDisplays;local d=E.Settings('displays')
  M.StopPreview()
  if d.loot.enabled then M.TogglePreview('loot',true)end
  if not E.CombatTextLoader and d.combat.enabled then M.TogglePreview('combat',true)end
  attachDisplayFeeds()
  return d.loot.enabled or not E.CombatTextLoader and d.combat.enabled
 end
end
local function attachHorizontalTimers()
 local H=E.Resources and E.Resources.HorizontalTimers
 if not H or not H.SetLayoutPreview(true)then return false end
 S.editingHorizontal=H
 for _,entry in ipairs(H.entries)do
  local id=entry.id;local bar=H.bars[id]
  if bar and H.Replaces(entry.source)then
   local function save(dx,dy,factor,keyboard)
    local x,y=bar:GetCenter();local px,py=UIParent:GetCenter()
    if not x or not px then return false,'Bar position is unavailable.'end
    local relative=bar:GetEffectiveScale()/uiScale()
    x,y=x*relative-px,y*relative-py
    if keyboard then x,y=x+dx/uiScale(),y+dy/uiScale()end
    H.SetPosition(id,x,y,H.Scale(id)*factor)
    return true
   end
   local h=add(bar,entry.title,function()return H.Scale(id)end,save,H.Apply,.5,2,nil,'resources')
   h.settingsModule,h.settingsSection='horizontalBars',id=='cast'and'horizontal_timers'or'horizontal_swings'
   h.getOption=function(key)
    if key=='scale'then return H.Scale(id)*100 end
    if key=='borderless'then return H.Borderless(id)end
    if id=='cast'and (key~='showCastIcon'or H.config.castStyle~=1)then
     local option=H.CastOption(key)
     if option~=nil then return option end
    end
    local width,height=H.Size(id)
    if key=='width'then return width elseif key=='height'then return height end
   end
   h.setOption=function(key,value)
    if key=='scale'then H.SetLayoutOption(id,key,math.max(.5,math.min(2,value/100)))
    elseif key=='width'then H.SetLayoutOption(id,key,math.max(70,math.min(460,value)))
    elseif key=='height'then H.SetLayoutOption(id,key,math.max(8,math.min(38,value)))
    elseif key=='borderless'then H.SetLayoutOption(id,key,value)
    elseif id=='cast'then H.SetCastOption(key,value)end
   end
   h.resetOptions=function()H.SetLayoutOption(id)end
   guideVisibility(h,entry.title,H.IsHidden(id),function(hidden)H.SetLayoutOption(id,'hidden',hidden or nil)end)
  end
 end
 return true
end
function S.PreviewPositioned(id)
 if not positioned(id)then return false,'This display cannot be previewed right now.'end
 S.ShowPreviewBack(id)
 return true
end
local function gridGrip(h,origin,fallback)
 local corner=fallback
 if origin then
  corner=(origin:find('TOP',1,true)and'BOTTOM'or'TOP')..(origin:find('LEFT',1,true)and'RIGHT'or'LEFT')
 end
 h.grip:ClearAllPoints();h.grip:SetPoint(corner,h,corner)
 local left,top=corner:find('LEFT',1,true),corner:find('TOP',1,true)
 h.grip.art:SetTexCoord(left and 1 or 0,left and 0 or 1,top and 1 or 0,top and 0 or 1)
end
local function reflowCount(growth,dx,dy,columns,pitch,limit)
 local distance=growth==2 and -dx or growth==3 and dy or growth==4 and -dy or dx
 return math.max(1,math.min(limit,columns+math.floor(distance/pitch+.5)))
end
local trackerNumbers={alpha={'opacity',0,100},iconSize={'size',12,64},columns={'perLine',1,20},limit={'limit',1,40},gap={'gap',0,20}}
local trackerFeatures={tracker_missing='missing',tracker_procs='procs',tracker_priorityDebuffs='priorityDebuffs',tracker_triggers='triggers',tracker_cooldowns='cooldowns'}
local trackerSections={missing='tracker_missing',procs='tracker_procs',priorityDebuffs='tracker_priorityDebuffs',triggers='tracker_triggers',cooldowns='tracker_cooldowns'}
local function attachTracker(key)
 local M=E.PlayerAuras;local T=M and M.Trackers
 if not T or not T.ready then return end
 local cfg=T.Settings()
 local target,g=T.groups[key],cfg[key]
 if not target or not T.GroupEnabled(cfg,key)then return end
 local h=add(target,T.GroupLabel(key),function()return g.scale or 1 end,function(dx,dy,f)
  g.x=g.x+dx/uiScale();g.y=g.y+dy/uiScale();g.scale=math.max(.25,math.min(2,(g.scale or 1)*f))
 end,nil,.25,2,nil,'auras')
 h.settingsModule,h.settingsSection='auraTrackers',trackerSections[key]
 local function updateGrip()gridGrip(h,M.GridOrigin and M.GridOrigin(g.growth,g.wrap),'BOTTOMRIGHT')end
 h.apply=function()T.Render(GetTime());updateGrip()end
 h.gridSize=function()return g.perLine,(g.size+g.gap)*target:GetEffectiveScale()end
 h.reflow=function(dx,dy,columns,pitch)
  local value=reflowCount(g.growth,dx,dy,columns,pitch,20)
  if g.perLine==value then return false end
  g.perLine=value;return true
 end
 h.getOption=function(option)
  local field=trackerNumbers[option]
  if field then return g[field[1]] end
  if option=='scale'then return (g.scale or 1)*100 end
  if option=='growth'then return g.growth end
  if option=='alignment'then return g.align or 1 end
  if (option=='wrapRows'and g.growth<=2)or(option=='wrapColumns'and g.growth>2)then return g.wrap end
 end
 h.setOption=function(option,value)
  local field=trackerNumbers[option]
  if field then g[field[1]]=math.max(field[2],math.min(field[3],math.floor(value+.5)))
  elseif option=='scale'then g.scale=math.max(.25,math.min(2,value/100))
  elseif option=='growth'then g.growth=value
  elseif option=='alignment'then g.align=value
  elseif option=='wrapRows'or option=='wrapColumns'then g.wrap=value end
 end
 guideVisibility(h,T.GroupLabel(key),g.hidden==true,function(hidden)
  g.hidden=hidden or nil
 end)
 updateGrip()
 return h
end
local function attachCombatTimers()
 local timers=E.PlayerAuras and E.PlayerAuras.CombatTimers
 if not timers then return end
 local settings=timers.Settings()
 local first
 for _,key in ipairs(timers.keys)do
  local g=settings[key]
  if g.mode>1 then
   if not first then timers.Preview(true);S.editingTimers=timers end
   local function refresh()timers.Preview(true)end
   local h=add(timers.frames[key],timers.labels[key],function()return g.scale end,function(dx,dy,factor)
    g.x,g.y=g.x+dx/uiScale(),g.y+dy/uiScale()
    g.scale=math.max(.5,math.min(2,g.scale*factor))
   end,refresh,.5,2,nil,'auras',true)
   -- Keep the entire scale and all lanes clickable above the sample and HUD.
   if h.SetHitRectInsets then h:SetHitRectInsets(0,0,-15,0)end
   h:SetFrameLevel(math.max(100,timers.frames[key]:GetFrameLevel()+80))
   h.timerGroup=true
   h.settingsModule,h.settingsSection='auraTrackers','tracker_combatTimers'
   local limits={scale={50,200},limit={1,16}}
   if g.mode==2 then limits.width={110,420};limits.height={14,32}
   elseif g.mode==4 then limits.width={200,640};limits.iconSize={22,64}
   else limits.iconSize={22,64}end
   local function field(option)
    if g.mode==4 and settings.minimalTimeline then
     if option=='width'then return 'miniWidth'end
     if option=='iconSize'then return 'miniSize'end
    end
    if option=='width'and g.mode==4 then return 'timelineWidth'end
    return option=='iconSize'and'size'or option
   end
   local function shared(option)
    return g.mode==4 and (option=='minimalTimeline'or option=='timelineUpwards'or option=='timelineAuras'or option=='timelineBackground'
     or option=='myBuffs'and settings.timelineAuras~=3)
   end
   h.getOption=function(option)
    if shared(option)then return settings[option]end
    if not limits[option]then return end
    if option=='scale'then return math.floor(g.scale*100+.5)end
    return g[field(option)]
   end
   h.setOption=function(option,value)
    if shared(option)then settings[option]=value;return end
    local bounds=limits[option];if not bounds then return end
    value=math.max(bounds[1],math.min(bounds[2],math.floor(value+.5)))
    if option=='scale'then g.scale=value/100 else g[field(option)]=value end
   end
   guideVisibility(h,timers.labels[key],g.hidden==true,function(hidden)g.hidden=hidden or nil end)
   first=first or h
  end
 end
 return first
end
local focusButton,bindingOwner,arrowsBound
local arrows={{'UP',0,1},{'DOWN',0,-1},{'LEFT',-1,0},{'RIGHT',1,0}}
function S.ArrangementMover()
 if not S.active or not S.layoutEditing or S.bindingLayout or InCombatLockdown()then return end
 local h=E.GetSelectedLayoutMover and E.GetSelectedLayoutMover()
 if h and not h.drag and not h.dragging then return h end
end
function S.AlignMover(h,reference,axis)
 if not h or h~=S.ArrangementMover()or not h.nudge or reference and not reference:IsVisible()then return false end
 local dx,dy=E.LayoutAlignOffset(h,reference or UIParent,axis)
 if not dx then return false,'Frame geometry is unavailable.'end
 if dx~=0 or dy~=0 then return h:nudge(dx,dy)end
 return true
end
function S.MoverLayoutValue(h)
 local name=h.nativeName
 local move=name and S.moves[name]
 local value=name and N and (move and move.previewValue or N.Get(name))
 return type(value)=='table'and value or {}
end
function S.SetMoverComboPoints(h,value)
 if h~=S.ArrangementMover()or not S.CanEditTargetCombo(h)then return false end
 local ok,message=S.StageNative('TargetFrame',0,0,1)
 if not ok then return false,message end
 S.moves.TargetFrame.comboPoints=N.NormalizeComboPoints(value)or{}
 S.previewMoved=true;h.apply()
 return true
end
function S.SetMoverAttachment(h,target)
 local name=h.nativeName
 if h~=S.ArrangementMover()or not (N and N.CanAttachFrame(name))then return false end
 if target and not N.CanAttach(name,target)then return false,'This attachment would create an anchor cycle or use an unavailable frame.'end
 local ok,message=S.StageNative(name,0,0,1)
 if not ok then return false,message end
 local m=S.moves[name]
 local px,py=UIParent:GetCenter()
 if not(px and py and m.frame:GetCenter())then return false,'Frame geometry is unavailable.'end
 local x,y=nativeOffset(name,m.frame,px,py)
 local value=clone(S.MoverLayoutValue(h))
 value.x,value.y=x,y
 value.attachment=target and {target=target}or nil
 if target and not N.UpdateAttachment(value)then return false,'The attachment target has no usable position.'end
 m.x,m.y=x*uiScale()-m.dx,y*uiScale()-m.dy
 m.previewValue,m.attachmentChanged=value,true
 S.previewMoved=true;h.apply()
 return true
end
function S.SetMoverVisibilityRule(h,rule)
 if h~=S.ArrangementMover()or not(N and N.VisibilityChoices)then return false end
 local name=h.nativeName
 for _,choice in ipairs(N.VisibilityChoices(name)or{})do
  if choice.value==rule then
   local ok,message=S.StageNative(name,0,0,1)
   if not ok then return false,message end
   local m=S.moves[name]
   local value=clone(S.MoverLayoutValue(h))
   value.visibilityRule=rule or nil
   m.previewValue,m.visibilityChanged=value,true
   S.previewMoved=true;h.apply()
   return true
  end
 end
 return false,'This visibility rule is unavailable for the frame.'
end
local function nudgeTarget()
 if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()then return end
 if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()then return end
 local h=S.ArrangementMover()
 if h and h.nudge then return h end
end
local function clearArrowBindings()
 if not arrowsBound then return end
 -- The secure combat state clears the overrides once protected calls are locked.
 if not InCombatLockdown()then ClearOverrideBindings(bindingOwner)end
 arrowsBound=nil
end
local function createArrowBindings()
 bindingOwner=CreateFrame('Frame',nil,UIParent,'SecureHandlerStateTemplate')
 bindingOwner:SetAttribute('_onstate-combat',[[if newstate=='locked' then self:ClearBindings() end]])
 RegisterStateDriver(bindingOwner,'combat','[combat] locked; ready')
 for _,arrow in ipairs(arrows)do
  local button=CreateFrame('Button','StormUIArrangeNudge'..arrow[1],bindingOwner)
  button:RegisterForClicks('LeftButtonDown')
  button:SetScript('OnClick',function()
   local h=nudgeTarget();if not h then return end
   local step=(E.CPA.IsClientFlag(IsShiftKeyDown())and 10 or 1)*uiScale()
   h:nudge(arrow[2]*step,arrow[3]*step)
  end)
  button:Hide()
 end
end
local function updateArrowBindings()
 if not nudgeTarget()then clearArrowBindings();return end
 if arrowsBound or not (SetOverrideBindingClick and ClearOverrideBindings and RegisterStateDriver)then return end
 if not bindingOwner then createArrowBindings()end
 for _,arrow in ipairs(arrows)do
  local key=arrow[1]
  local name='StormUIArrangeNudge'..key
  SetOverrideBindingClick(bindingOwner,false,key,name,'LeftButton')
  SetOverrideBindingClick(bindingOwner,false,'SHIFT-'..key,name,'LeftButton')
 end
 arrowsBound=true
end
function S.RefreshFocus()
 refreshComboSample()
 local f=S.previewBack
 if not focusButton or not f then return end
 local selected=E.GetSelectedLayoutMover()
 focusButton:SetText(S.focused and 'Show all'or 'Focus')
 if f.focusName then
  if S.focused then
   f.focusName:SetText(selected and E.LayoutMoverTitle()or 'Choose a frame')
   f.moveHint:Hide();f.focusName:Show()
   for _,tab in ipairs(f.filters)do tab:Hide()end
   f.bind:Hide();f.addBar:Hide()
   local right=f.cancel:IsShown()and f.cancel or f.settings:IsShown()and f.settings
   local width=f.back:GetWidth()+(right and right:GetWidth()+4 or 0)
   f.back:ClearAllPoints();f.back:SetPoint('TOPLEFT',f,'TOPLEFT',(f:GetWidth()-width)/2,-5)
   if right then right:ClearAllPoints();right:SetPoint('LEFT',f.back,'RIGHT',4,0)end
  else f.focusName:Hide()end
 end
 if S.RefreshLayoutTools then S.RefreshLayoutTools()end
end
function S.LeaveFocus()
 if not S.focused then return false end
 S.focused=nil
 E.SetLayoutMoverFocus(false)
 S.RefreshFocus()
 local f=S.previewBack
 if f and f:IsShown()and S.layoutEditing and f.focusName and focusButton:IsShown()then S.ShowPreviewBack(f.feature)end
 return true
end
function S.ToggleFocus()
 if not S.layoutEditing or InCombatLockdown()or not focusButton or not focusButton:IsVisible()then return end
 if S.LeaveFocus()then return end
 S.focused=true
 E.SetLayoutMoverFocus(true)
 S.RefreshFocus()
end
local function showArrangeTools()
 local W,toolbar=E.ConfigWidgets,S.previewBack
 if not (toolbar and W and E.SetLayoutMoverFocus)then return end
 if not focusButton then
  focusButton=W.button(toolbar,'Focus',76,S.ToggleFocus)
  toolbar.focusButton=focusButton
  focusButton:SetPoint('BOTTOMRIGHT',toolbar,'BOTTOMRIGHT',-6,5)
  focusButton:SetScript('OnUpdate',updateArrowBindings)
  focusButton:HookScript('OnHide',function()
   clearArrowBindings()
   S.LeaveFocus()
  end)
  if W.tip then W.tip(focusButton,'Alt-click a frame to isolate it or return to all frames. Arrow keys move one pixel. Hold Shift for ten. Escape leaves focus after closing settings.')end
 end
 focusButton:Show()
 S.RefreshFocus()
 updateArrowBindings()
end
function S.Arrange(feature)
 if not S.active or InCombatLockdown()then return false,'Arrange setup outside combat.'end
 local trackerKey=trackerFeatures[feature]
 local tracker=trackerKey and E.PlayerAuras and E.PlayerAuras.Trackers
 local featureModule=(trackerKey or feature=='tracker_combatTimers')and'auras'or feature
 if featureModule and featureModule~='minimap'and not S.Enabled(featureModule)then return false,'Enable this feature before arranging it.'end
 if E.StormBar then E.StormBar.RestoreEdges()end
 S.layoutEditing=true;S.holdPreview=true;S.layoutOverview=feature==nil or nil;S.layoutFeature=feature
 local shown,problem=false,nil
 local scope=S.arrangementScope or 'storm'
 local storm=feature and feature~='playerframe' or not feature and scope=='storm'
 if E.StormBar then
  E.StormBar.SetEditing(storm and (not feature or feature=='stormbar')and S.Enabled('stormbar'))
  if feature=='stormbar'then shown=true end
 end
 local native=feature=='playerframe'or not feature and scope=='native'
 if native then
  for name,m in pairs(S.moves)do
   if not m.liveGeometry and (m.dx~=0 or m.dy~=0 or m.factor~=1 or m.hidden~=nil or m.alpha~=nil or m.width or m.height
    or m.attachmentChanged or m.visibilityChanged or m.comboPoints)then
    replayNative(name,m)
   end
  end
  if N then N.Apply()end
  for _,entry in ipairs(nativeUnits)do if attachNativeGuide(entry[1],entry[2])then shown=true end end
  if not feature then
   local interface=E.Interface
   local rep=interface and interface.ReputationGuideTarget and interface.ReputationGuideTarget()
   if rep then
    local guide=placeGuide('ReputationWatchBar',rep,nil,nil,1)
    if guide then
     local h=add(guide,'Reputation bar',nil,nil,nil,nil,nil,true,'interface')
     h:SetScript('OnDragStart',nil);h:SetScript('OnDragStop',nil)
     h:EnableMouseWheel(false);h.nudge=nil;h.visibilitySubject='reputation bar'
     h.settingsModule,h.settingsSection='interface','experience'
     guideVisibility(h,'Reputation bar',E.CPA.Get('interface','experience.hideReputation',false),interface.SetReputationHidden)
     shown=true
    end
   end
   local nativeCast=E.Resources and E.Resources.NativeCastVisibility
   for _,entry in ipairs(nativeExtras)do
    if not(nativeCast and nativeCast.IsHiding and nativeCast.IsHiding(_G[entry[1]]))then attachNativeGuide(entry[1],entry[2])end
   end
   for _,entry in ipairs(partyFrames)do attachNativeGuide(entry[1],entry[2])end
   if not(E.ModuleEnabled('actionBars')and E.CPA.Get('interface','actionLayout.enabled',false))or (N and N.Get('VehicleMenuBar'))then
    attachNativeGuide('VehicleMenuBar','Vehicle controls')
   end
   local fullExit,standaloneExit=VehicleMenuBarLeaveButton,MainMenuBarVehicleLeaveButton
   local exit=fullExit and (fullExit:IsVisible()or not standaloneExit)and fullExit or standaloneExit
   if exit and attachNativeGuide(exit:GetName(),'Leave vehicle button')then shown=true end
   attachPartyGroup();attachMinimap(true)
   if attachNativeGuide(minimapHeader,'Minimap zone title')then shown=true end
   if N and N.BackpackAnchor and N.BackpackAnchor()then
    local bags=E.Settings('bags')
    if IsBagOpen and IsBagOpen(0)and not(bags.enabled~=false and bags.unified and bags.unified.enabled)then
     showNativeBags(true)
    end
    if attachNativeGuide(backpackAnchor,'Backpack anchor')then shown=true end
   end
  end
 end
 if storm then
  if (not feature or feature=='tracker_combatTimers'or feature=='auras')and S.Enabled('auras')then
   local timer=attachCombatTimers()
   if timer then
    shown=true
    if feature=='tracker_combatTimers'then showVisibilityMenu(timer)end
   end
  end
  if tracker and tracker.Preview(trackerKey)then
   S.editingTracker=tracker
   local handle=attachTracker(trackerKey)
   if handle then showVisibilityMenu(handle);shown=true end
  end
  if (not feature or feature=='resources'or feature=='horizontalTimers')and attachHorizontalTimers()then shown=true end
  for _,kind in ipairs({'resources','auras','alerts','nameplates'})do
   if (not feature or feature==kind)and S.Enabled(kind)and E.SetModulePreview(kind,true)then S.AttachPreview(kind);shown=true end
  end
  local rack=E.GearRack or E.ItemRackIntegration
  if (not feature or feature=='itemrack')and S.Enabled('itemrack')and rack
   and rack.CanPreview()and E.SetModulePreview('itemrack',true)then
   S.AttachPreview('itemrack');shown=true
  end
  if not feature or feature=='minimap'then
   if attachMinimap()or feature=='minimap'and attachMinimap(true)then shown=true end
  end
  for _,kind in ipairs({'actionbars','experience','displays','questing','bags','combatMeter','nearby'})do
   if (not feature or feature==kind)and S.Enabled(kind)and(kind~='nearby'or feature or E.Settings('nearby').showList)and(kind~='bags'or E.CPA.Get('bags','unified.enabled',false))then
    local ok,message=positioned(kind,feature==nil)
    if ok then shown=true elseif feature==kind then problem=message end
   end
  end
 end
 local groups=E.GroupFramesLoader
 if groups and (feature=='groupFrames'or not feature and scope=='groupFrames')then
  local ok,message=groups.OpenArrangement()
  if ok then shown=true elseif feature=='groupFrames'then problem=message end
 end
 if (feature=='combatText'or not feature and scope=='combatText')and S.Enabled('combatText')then
  local ok,message=positioned('combatText',feature==nil)
  if ok then shown=true elseif feature=='combatText'then problem=message end
 end
 if feature and not shown then S.EndLayout();return false,problem or'This feature has no layout sample available.'end
 S.ShowPreviewBack(feature=='combatText'and feature or nil)
 showArrangeTools()
 if groups and S.previewBack then groups.AnchorArrangement(S.previewBack)end
 return true
end
function S.SetArrangementFilter(scope)
 if not S.active or not S.layoutOverview or InCombatLockdown()then return false end
 if scope~='storm'and scope~='native'and scope~='groupFrames'and scope~='combatText'then return false end
 if scope==(S.arrangementScope or 'storm')then return true end
 S.arrangementScope=scope
 S.ClosePreviews(true)
 return S.Arrange()
end
function S.EndLayout(keepArrangement)
 local restoreBar=S.layoutEditing
 local I=E.Interface
 if focusButton then focusButton:Hide()end
 if S.layoutEditing then E.CPA.CloseArrangementPanel()end
 if E.GroupFramesLoader then E.GroupFramesLoader.CloseArrangement()end
 S.layoutEditing,S.holdPreview,S.layoutOverview,S.layoutFeature=nil,nil,nil,nil
 refreshComboSample()
 if not keepArrangement then
  S.arrangementScope,S.legacyLayoutFrames=nil,nil
  S.groupArrangeContext,S.groupPreview=nil,nil
  S.RestoreNativePreviews()
 elseif not InCombatLockdown()then
  local replayed
  for name,m in pairs(S.moves)do
   if m.needsReplay then
    replayNative(name,m)
    replayed=true
   end
  end
  if replayed and N then N.Apply()end
 end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if I and S.editingXP and I.SetSetupXPMover then I.SetSetupXPMover(false)end
 if I and S.editingActions then
  if I.LockActionMovers then I.LockActionMovers()end
  if I.CloseActionBarEditor then I.CloseActionBarEditor()end
 end
 if S.editingCombat and E.CombatText then E.CombatText.SetUnlocked(false)end
 if E.PlayerFrame and E.PlayerFrame.TargetRange then E.PlayerFrame.TargetRange.SetEditing(false)end
 if E.Nearby then E.Nearby.StopPreview()end
 if E.ProgressBanners then E.ProgressBanners.PreviewQuest(false)end
 if S.combatMeterSample and S.combatMeterSample:IsShown()then
  if E.CombatMeterLoader then E.CombatMeterLoader.CloseAppearance(S.combatMeterSample)end
  S.combatMeterSample:Hide()
  if E.CombatMeter then E.CombatMeter.SetEditing(false)end
 end
 if S.editingHorizontal then S.editingHorizontal.SetLayoutPreview(false);S.editingHorizontal=nil end
 if S.editingTracker then S.editingTracker.StopPreview();S.editingTracker=nil end
 if S.editingTimers then S.editingTimers.Preview(false);S.editingTimers=nil end
 if S.editingGearRack then
  local rack=E.GearRack or E.ItemRackIntegration
  if rack then rack.CloseTrinketEditor()end
  S.editingGearRack=nil
 end
 S.editingXP,S.editingActions,S.editingCombat,S.editingBags=nil,nil,nil,nil
 S.bagSampleHidden,S.nameplateSampleHidden=nil,nil
 if S.featureSample then S.featureSample:Hide()end
 for _,guide in pairs(nativeGuides)do guide:Hide()end
 if S.hiddenNativeBags then showNativeBags(false)end
 local unified=E.Bags and E.Bags.Unified
 if unified and unified.outline then unified.outline:Hide()end
 if S.restoreUnifiedBag and OpenBag and not IsBagOpen(0)then OpenBag(0)end
 S.restoreUnifiedBag=nil
 if restoreBar and E.StormBar then
  if E.StormBar.Editing()then E.StormBar.SetEditing(false)else E.StormBar.Refresh()end
 end
end
local function layoutNameplateLabels(driver)
 if not S.layoutEditing or not driver.movers[1].target:IsVisible()then return end
 local blocked={}
 local gap=3*uiScale()
 for _,mover in ipairs(driver.movers)do
  local target=mover.target
  local x,y=target:GetCenter()
  if x and y and target:IsVisible()then
   -- Frame coordinates are in each frame's own scale, including aura hover growth.
   local scale=target:GetEffectiveScale()
   x,y=x*scale,y*scale
   local w,h=target:GetWidth()*scale/2,target:GetHeight()*scale/2
   blocked[#blocked+1]={mover=mover,x=x,y=y,left=x-w,right=x+w,bottom=y-h,top=y+h}
  end
 end
 for i=1,#blocked do
  local box=blocked[i]
  local mover=box.mover
  local scale=mover:GetEffectiveScale()
  local label=mover.label
  local halfWidth=label:GetStringWidth()*scale/2
  local left,right=box.x-halfWidth,box.x+halfWidth
  local height=(label.GetStringHeight and label:GetStringHeight()or 10)*scale
  local below=i>1 and box.y<blocked[1].y
  local ownEdge=below and box.bottom or box.top
  local edge=ownEdge+(below and -gap or gap)
  -- Move outward past any intersecting frame or label. A move can cross an earlier obstacle.
  repeat
   local previous=edge
   for _,other in ipairs(blocked)do
    local bottom,top=below and edge-height or edge,below and edge or edge+height
    if left<other.right+gap and right>other.left-gap and bottom<other.top+gap and top>other.bottom-gap then
     edge=below and other.bottom-gap or other.top+gap
    end
   end
  until edge==previous
  local point,relative=below and 'TOP'or'BOTTOM',below and 'BOTTOM'or'TOP'
  local offset=(edge-ownEdge)/scale
  local current,_,_,_,y=label:GetPoint(1)
  if current~=point or math.abs((y or 0)-offset)>.01 then
   label:ClearAllPoints();label:SetPoint(point,mover,relative,0,offset)
  end
  blocked[#blocked+1]={left=left,right=right,bottom=below and edge-height or edge,top=below and edge or edge+height}
 end
end
function S.AttachPreview(kind)
 local function colored(target,label,scale,save,applyChanges,low,high,cosmetic,independent)
  return add(target,label,scale,save,applyChanges,low,high,cosmetic,kind,independent)
 end
 if kind=='combatText'and E.CombatText then S.editingCombat=E.CombatText.SetUnlocked(true)
 elseif kind=='resources'then
  local R=E.Resources
  local target
  for _,key in ipairs({'health','mana','shield'})do
   local meter=R.meters and R.meters[key]
   if meter and meter.root and meter.root:IsShown()then target=meter.root;break end
  end
  target=target or R.meters and R.meters.health and R.meters.health.root
  if not target or not R.GetSettings then return end
  local d=R.GetSettings()
  local h=colored(target,'Resources',function()return d.parallelScale end,function(dx,dy,f)
   d.parallelX=d.parallelX+dx/uiScale();d.parallelY=d.parallelY+dy/uiScale();d.parallelScale=math.max(.1,math.min(3,d.parallelScale*f))
  end,function()R.ApplySettings();S.AttachPreview(kind)end,.1,3,nil,true)
  if h then
   h.settingsModule='resources'
   local function spacingOption(key)
    local field=R.MoverSpacing and R.MoverSpacing[key]
    if field and (not field.visible or field.visible())then return field end
   end
   h.getOption=function(key)
    local field=spacingOption(key)
    if field then return R.Get(field.key)end
   end
   h.setOption=function(key,value)
    local field=spacingOption(key)
    if field then
     value=math.max(field.min,math.min(field.max,value))
     R.Set(field.key,math.floor(value/field.step+.5)*field.step,true)
    end
   end
   guideVisibility(h,'Resources',d.layoutHidden==true,function(hidden)d.layoutHidden=hidden or nil end)
  end
 elseif kind=='playerframe'then
  local V=E.PlayerFrame.PreviewUI
  if not V or not V.root then return end
  for _,unit in ipairs({'player','target','targettarget'})do
   local target=V.samples[unit];local name=unit=='player'and'PlayerFrame'or unit=='target'and'TargetFrame'or'TargetFrameToT'
   if nativeFrame(name)then
    local h=colored(target,unit..' - move / scale',function()local m=S.moves[name];return m and m.factor or 1 end,
     function(dx,dy,f,keyboard)
      local ok,message=S.StageNative(name,dx,dy,f)
      if ok then
       target:SetScale(target:GetScale()*f)
       local p={};for i=1,target:GetNumPoints()do p[i]={target:GetPoint(i)}end
       if keyboard then
        local scale=target:GetEffectiveScale()
        target:ClearAllPoints()
        for _,point in ipairs(p)do
         point[4],point[5]=(point[4]or 0)+dx/scale,(point[5]or 0)+dy/scale
         target:SetPoint(unpack(point,1,5))
        end
       end
       S.moves[name].sample={points=p,scale=target:GetScale()}
      end
      return ok,message
     end,nil,.25,2)
    local move=S.moves[name]
    if move and move.sample and not h.appliedDraft then
     target:ClearAllPoints();for _,p in ipairs(move.sample.points)do target:SetPoint(unpack(p))end;target:SetScale(move.sample.scale)
    end
    h.appliedDraft=true
    h.restore=true
   end
  end
 elseif kind=='itemrack'then
  local rack=E.GearRack or E.ItemRackIntegration
  local h=colored(rack.sample,'Gear Rack trinkets',rack.Scale,function(dx,dy,f)
   rack.Place(dx/uiScale(),dy/uiScale(),f)
  end,function()rack.Preview(true);rack.RefreshTrinketEditor()end)
  if h then
   S.editingGearRack=true
   h.cornerScale=true
   guideVisibility(h,'Gear Rack trinkets',rack.TrinketsHidden(),rack.SetTrinketsHidden,rack.OpenTrinketEditor)
  end
 elseif kind=='auras'then
  local M=E.PlayerAuras
  if not M.Settings or not M.bars then return end
  local s=M.Settings()
  for _,key in ipairs({'Buffs','Debuffs'})do local target=M.bars[key];local scaleKey=key=='Buffs'and'buffScale'or'debuffScale'
   if target and target:IsShown()then
    local x,y,point
    local prefix=key=='Buffs'and'buff'or'debuff'
    local limit=16
    local columnKey=prefix..'IconsPerRow'
    local h=colored(target,key,function()return s[scaleKey]or 1 end,function(dx,dy,f)
     if f~=1 then s[scaleKey]=math.max(.25,math.min(2,(s[scaleKey]or 1)*f))
     elseif dx~=0 or dy~=0 then return M.SaveRowPosition(target,x,y,dx,dy,point)end
    end,function()M.ApplySettings();S.AttachPreview(kind)end)
    h.settingsModule,h.settingsSection='auras',key
    h.capture=function()x,y,point=M.RowPosition(target)end
    local origin=M.RowOrigin and M.RowOrigin(target,s)
    if M.RowFootprint then
     local width,height=M.RowFootprint(target,s)
     if width and height then
      local point=origin or target:GetPoint(1)or'TOPLEFT'
      h:ClearAllPoints();h:SetPoint(point,target,point)
      h:SetSize(width,height)
     end
    end
    local growth=s[prefix..'Growth']or(key=='Buffs'and 1 or 2)
    local corner=growth==2 and 'BOTTOMLEFT'or growth==3 and'TOPRIGHT'or'BOTTOMRIGHT'
    gridGrip(h,origin,corner)
    h.gridSize=function()
     local gap=target.gridGap or 2
     return target.columns,(target.iconSize+gap)*target:GetEffectiveScale()
    end
    h.reflow=function(dx,dy,columns,pitch)
     local growth=s[prefix..'Growth']or(key=='Buffs'and 1 or 2)
     local value=reflowCount(growth,dx,dy,columns,pitch,limit)
     if s[columnKey]==value then return false end
     s[columnKey]=value;return true
    end
    h.getOption=function(key)
     if key=='scale'then return (s[scaleKey]or 1)*100 end
     if key=='gap'then return s[prefix..'Gap']or 2 end
     if key=='columns'then return target.columns end
     if key=='limit'then return target.limit end
     if key=='growth'then return s[prefix..'Growth']or(key=='Buffs'and 1 or 2)end
     if (key=='wrapRows'and growth<=2)or(key=='wrapColumns'and growth>2)then return s[prefix..'Wrap']or 1 end
     if key=='stacks'then return not s['hide'..(target.buff and'Buff'or'Debuff')..'Stacks']end
    end
    h.setOption=function(key,value)
     if key=='scale'then s[scaleKey]=math.max(.25,math.min(2,value/100))
     elseif key=='gap'then s[prefix..'Gap']=math.max(0,math.min(20,math.floor(value+.5)))
     elseif key=='columns'then s[columnKey]=math.max(1,math.min(limit,math.floor(value+.5)))
     elseif key=='limit'then s[prefix..'Limit']=math.max(1,math.min(64,math.floor(value+.5)))
     elseif key=='growth'then s[prefix..'Growth']=value
     elseif key=='wrapRows'or key=='wrapColumns'then s[prefix..'Wrap']=value
     elseif key=='stacks'then s['hide'..(target.buff and'Buff'or'Debuff')..'Stacks']=not value end
    end
    local visibility='showCPA'..key
    guideVisibility(h,key,s[visibility]==false,function(hidden)s[visibility]=not hidden;return true end)
   end
  end
  attachTracker('missing');attachTracker('procs');attachTracker('priorityDebuffs');attachTracker('triggers');attachTracker('cooldowns')
 elseif kind=='nameplates'then
  local N=E.Nameplates;local rec=N.preview
  if rec then local s=E.Settings('nameplates');local h=colored(rec.plate,'Nameplate',function()return(s.npScalePercent or 57.5)/100 end,
   function(_,_,f)s.npScalePercent=math.max(20,math.min(150,(s.npScalePercent or 57.5)*f))end,function()N.ApplySettings();S.AttachPreview(kind)end,.2,1.5,nil,true)
   local movers={h}
   h.nudge=nil
   h.restore=true
   h.settingsModule='nameplates';h.visibilitySubject='sample'
   guideVisibility(h,'Nameplate',S.nameplateSampleHidden,function(hidden)
    S.nameplateSampleHidden=hidden or nil
    rec.plate:SetAlpha(hidden and 0 or 1)
   end)
   for _,row in ipairs({{rec.iconsHost,rec.root,'Debuffs','npXOffset','npYOffset',0,1,'npDebuffs','debuffs'},
                        {rec.buffHost,rec.buffHost,'Buffs','npBuffXOffset','npBuffYOffset',0,-18,'npBuffs','buffs'}})do
    if row[1] and row[2]:GetWidth()>0 and row[1]:IsShown()then
     local handle=colored(row[1],row[3],function()return 1 end,function(dx,dy)
      local scale=row[2]:GetEffectiveScale()
      s[row[4]]=math.max(-200,math.min(200,(s[row[4]]or row[6])+dx/scale))
      s[row[5]]=math.max(-200,math.min(200,(s[row[5]]or row[7])+dy/scale))
     end,function()N.ApplySettings();S.AttachPreview(kind)end,nil,nil,true,true)
     movers[#movers+1]=handle
     handle.settingsModule,handle.settingsSection='nameplates',row[9]
     guideVisibility(handle,row[3],s.npDots==false or s[row[8]]==false,function(hidden)
      s[row[8]]=not hidden
      if not hidden then s.npDots=true end
     end)
    end
   end
   if S.layoutEditing then
    if not h.labelLayout then
     h.labelLayout=CreateFrame('Frame',nil,h)
     h.labelLayout:SetScript('OnUpdate',layoutNameplateLabels)
    end
    h.labelLayout.movers=movers;h.labelLayout:Show();layoutNameplateLabels(h.labelLayout)
   elseif h.labelLayout then
    h.labelLayout:Hide()
    for _,mover in ipairs(movers)do
     mover.label:ClearAllPoints();mover.label:SetPoint('BOTTOM',mover,'TOP',0,3)
    end
   end
  end
 elseif kind=='alerts'then
  local A=E.Alerts;local f=A.controller and A.controller.frame
  if f then local cfg=A.Settings().loc
   local h=colored(f,'Loss of Control',function()return cfg.frameScale or 1 end,function(dx,dy,factor,keyboard)
    if factor~=1 then cfg.frameScale=math.max(.25,math.min(2,(cfg.frameScale or 1)*factor))
    else
     local p,_,rp,x,y=f:GetPoint(1)
     if keyboard then
      local scale=f:GetEffectiveScale()
      x,y=(x or 0)+dx/scale,(y or 0)+dy/scale
     end
     cfg.framePoint,cfg.frameRelative,cfg.frameX,cfg.frameY=p,rp,x,y
    end
   end,function()A.ApplySettings();A.Preview(true);S.AttachPreview(kind)end,.25,2,nil,true)
   if h then
    h.settingsModule='alerts'
    guideVisibility(h,'Loss of Control',cfg.layoutHidden==true,function(hidden)cfg.layoutHidden=hidden or nil end)
   end
  end
 elseif kind=='cooldowns'and E.Cooldowns.preview then
  local f=E.Cooldowns.preview;local h=colored(f,'Sample only; action / gear layout stays with its owner',function()return 1 end,function()end,nil,.25,2,true)
  h.nudge=nil;h.restore=true
 end
end
end

end)()
;(function()
-- Compact first-run chooser. Configuration pages share the reversible draft.
do
local E=EpochModsStormscion;local S,W=E.Setup,E.ConfigWidgets
if not S or not W then return end
local HEIGHT=642
local TOOLBAR_WIDTH=380
local moduleIcons={
 nearby='Ability_Hunter_EagleEye',general='INV_Misc_Gear_01',bags='INV_Misc_Bag_08',playerframe='INV_Misc_Head_Human_02',
 stormbar='INV_Misc_PocketWatch_01',
 nameplates='Ability_Hunter_MarkedForDeath',auras='Spell_Holy_PowerWordShield',auraRows='Spell_Nature_HealingWay',resources='INV_Potion_76',
 healing='Spell_Holy_FlashHeal',alerts='Ability_Gouge',cooldowns='Spell_Nature_TimeStop',
 displays='INV_Misc_Coin_01',combatText='Ability_Warrior_BattleShout',actionbars='INV_Sword_04',experience='INV_Misc_Book_11',
 minimapControls='INV_Misc_Map_01',dungeonLoot='INV_Box_01',rings='INV_Jewelry_Ring_03',
 questing='INV_Letter_15',groupFrames='INV_Misc_GroupLooking',itemrack='INV_Chest_Plate04',combatMeter='Ability_Warrior_SavageBlow',
 automation='INV_Staff_08',characterStats='INV_Misc_Book_11',mouseover='Spell_Nature_FarSight',
}
local function result(ok,message)if ok==false and message then E.Print(message)end;if S.Refresh then S.Refresh()end;return ok end
local function enable(button,value)if value then button:Enable()else button:Disable()end end
local function hideChooser()
 if S.window then S.closing=true;S.window:Hide();S.closing=false end
end
local tooltip=W.tip
local function itemLabel(item)
 if item.name then return item.name end
 local route=E.GetConfigDestination(item.page or item.id)
 return route and route.title or item.id
end
local function arrangeButton(parent,width,hint)
 local button=W.button(parent,'Arrange frames',width,function()result(S.StartArrangement())end)
 tooltip(button,hint)
 return button
end
function S.ReviewSummary(section)
 local lines,seen={},{}
 for _,change in ipairs(section.changes)do
  local id=change.path[1]
  if not seen[id]then
   local title=id=='conditionalColors'and 'Spell colors'or itemLabel({id=id})
   lines[#lines+1]=title
   seen[id]=#lines
  end
  if change.path[2]=='enabled'and #change.path==2 then
   lines[seen[id]]=lines[seen[id]]..(change.value and ' · On'or ' · Off')
  end
 end
 return #lines>0 and table.concat(lines,'\n')or 'Already matches your settings.'
end
function S.StormBarPreview(plan,sections)
 local current=E.Profiles.SetupValues().stormbar or {}
 local enabled=current.enabled
 for _,section in ipairs(plan or {})do
  if section.id=='frames' and sections.frames then
   for _,change in ipairs(section.changes)do
    if change.path[1]=='stormbar' and change.path[2]=='enabled' then enabled=change.value end
   end
  end
 end
 if not enabled then return 'StormBar off · Optional in Frames and layout' end
 if current.bars then return 'StormBar on · Keeps your saved bars and edges' end
 return 'StormBar · Compact top edge · Reserve space · Hide in combat',true
end
local function showPresetReview(owner,mode)
 local panel=owner.presetReview
 if not panel then
  panel=CreateFrame('Frame',nil,owner);owner.presetReview=panel
  panel:SetSize(438,364);panel:SetPoint('CENTER',owner,'CENTER',0,-5)
  panel:SetFrameLevel(owner:GetFrameLevel()+12);panel:EnableMouse(true)
  E.CPA.SetPanelAppearance(panel,'popup',.99)
  panel.title=W.text(panel,'',18,-14,16,400)
  panel.edge=panel:CreateTexture(nil,'BACKGROUND')
  panel.edge:SetPoint('TOPLEFT',panel,'TOPLEFT',18,-41);panel.edge:SetSize(402,23)
  panel.edge:SetTexture(.12,.18,.24,1)
  panel.edgeLabel=W.text(panel,'',23,-46,10,392)
  panel.preserve=W.checkbox(panel,'Keep custom settings',-119,true,function(value)
   S.preservePreset=value;panel.Refresh()
  end)
  panel.preserve.label:SetWidth(355)
  tooltip(panel.preserve,'Keeps saved values that differ from the current preset defaults. Applies only the sections checked below.')
  panel.specialization=W.dropdown(panel,'General',215,function(anchor)
   local options={{value=0,label='General'}}
   for index,spec in ipairs(E.SpellRules and E.SpellRules.Specializations()or{})do
    local localized=GetTalentTabInfo and GetTalentTabInfo(index)
    options[#options+1]={value=index,label=localized or spec[1]}
   end
   E.ResourceChoiceMenu(anchor,options,S.specialization,function(value)S.specialization=value;panel.Refresh()end)
  end)
  panel.specialization:SetPoint('TOPLEFT',panel,'TOPLEFT',18,-78)
  panel.sectionRows={}
  for index,section in ipairs(S.presetGroups)do
   local check=W.checkbox(panel,section.label,-153-(index-1)*31,true,function(value)
    panel.sections[section.id]=value;panel.Refresh()
   end)
   check.label:SetWidth(370);panel.sectionRows[section.id]=check
  end
  panel.apply=W.button(panel,'Apply selected',133,function()
   if result(S.ApplyPreset(panel.mode,panel.sections,S.preservePreset))then panel:Hide()end
  end)
  panel.apply:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-18,14)
  local cancel=W.button(panel,'Back',72,function()panel:Hide()end)
  cancel:SetPoint('BOTTOMLEFT',panel,'BOTTOMLEFT',18,14)
  function panel.Refresh()
   local plan=S.PresetPlan(panel.mode,S.preservePreset)
   local preview,top=S.StormBarPreview(plan,panel.sections)
   panel.edgeLabel:SetText(preview)
   if top then panel.edge:Show()else panel.edge:Hide()end
   local chosen,localized=E.ClassRecommendations and E.ClassRecommendations(S.specialization)
   if S.specialization>0 and GetTalentTabInfo then localized=GetTalentTabInfo(S.specialization)end
   panel.specialization:SetText(localized or chosen and chosen.label or 'General')
   panel.preserve:SetChecked(S.preservePreset~=false)
   local any=false
   for _,section in ipairs(plan or{})do
    local row=panel.sectionRows[section.id]
    local count=#section.changes
    local label=('%s  ·  %d changes'):format(section.label,count)
    if section.preserved>0 then label=label..('  ·  %d kept'):format(section.preserved)end
    row.label:SetText(label)
    tooltip(row,S.ReviewSummary(section))
    enable(row,count>0)
    row:SetChecked(count>0 and panel.sections[section.id])
    any=any or count>0 and panel.sections[section.id]
   end
   enable(panel.apply,any and not InCombatLockdown())
  end
 end
 panel.mode=mode;panel.sections={}
 for _,section in ipairs(S.presetGroups)do panel.sections[section.id]=true end
 for _,preset in ipairs(S.presets)do
  if preset.id==mode then panel.title:SetText('Review '..preset.name..' preset');break end
 end
 panel.Refresh();panel:Show()
end
local function build()
 local f=CreateFrame('Frame','StormUISetup',UIParent);S.window=f;f:SetSize(824,HEIGHT);f.uiPopupBounds=true;f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
 f:SetPoint('TOP',UIParent,'TOP',0,-90);f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',function(self)self:StartMoving()end);f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 if E.CPA and E.CPA.SetBagPanelAppearance then E.CPA.SetBagPanelAppearance(f)
 else
  f:SetBackdrop({bgFile=[[Interface\RaidFrame\UI-RaidFrame-GroupBg]],edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],edgeSize=20})
 end
 local title=W.text(f,'Storm UI setup',20,-16,20,600);title:SetTextColor(.94,.81,.49)
 f.scope=W.checkbox(f,'Use as shared account profile',-52,false,function(value)S.shared=value;S.Refresh()end);f.scope.label:SetWidth(350)
 f.scope:ClearAllPoints();f.scope:SetPoint('TOPLEFT',f,'TOPLEFT',20,-52)
 f.scope.label:ClearAllPoints();f.scope.label:SetPoint('TOPLEFT',f,'TOPLEFT',44,-55)
 tooltip(f.scope,'Choose Character for this character only, or Shared to use these settings on characters assigned to the shared profile.')
 f.draft=W.text(f,'',420,-57,10,380);f.draft:SetJustifyH('RIGHT')
 local line=f:CreateTexture(nil,'ARTWORK');line:SetTexture('Interface\\Buttons\\WHITE8X8');line:SetVertexColor(.25,.4,.5,1);line:SetSize(784,1);line:SetPoint('TOPLEFT',f,'TOPLEFT',20,-84)
 f.rows={}
 f.presets={}
 for i,preset in ipairs(S.presets)do
  local card=E.CreateFocusChoice(f,253,36,true);f.presets[preset.id]=card
  card:SetPoint('TOPLEFT',f,'TOPLEFT',20+(i-1)*265,-94)
  card:SetScript('OnClick',function()showPresetReview(f,preset.id)end)
  tooltip(card,preset.tooltip)
 end
 f.presetUndo=W.button(f,'Undo preset',100,function()result(S.UndoPreset())end)
 f.presetUndo:SetPoint('TOPRIGHT',f,'TOPRIGHT',-20,-135)
 f.automationOptions=W.button(f,'Automation options',152,function()result(S.Configure('automation'))end)
 f.automationOptions:SetPoint('RIGHT',f.presetUndo,'LEFT',-8,0)
 tooltip(f.automationOptions,'Choose which merchant, bag and quest actions happen automatically.')
 local modes={{value='off',label='Off'},{value='essential',label='Essential'},{value='all',label='All'}}
 f.modes={}
 for index,kind in ipairs({'timer','icon'})do
  local name=kind=='timer'and'Bars' or'Icons'
  local b=W.dropdown(f,name,134,function(self)
   E.ResourceChoiceMenu(self,modes,S.ResourceDisplayMode(kind),function(value)S.ResourceDisplayMode(kind,value)end)
  end);b:SetPoint('TOPLEFT',f,'TOPLEFT',380+(index-1)*144,-403);f.modes[kind]=b
  tooltip(b,'Resources '..name..' in this setup. Essential keeps special timers and selected priority effects.')
 end
 f.selectedItem=S.items[2]or S.items[1]
 local viewport=CreateFrame('ScrollFrame',nil,f)
 viewport:SetPoint('TOPLEFT',f,'TOPLEFT',20,-162);viewport:SetSize(330,391)
 local content=CreateFrame('Frame',nil,viewport);content:SetSize(330,391);viewport:SetScrollChild(content)
 local scrollbar=CreateFrame('Slider',nil,f);E.UIControls.Scrollbar(scrollbar,10,391)
 scrollbar:SetPoint('TOPLEFT',viewport,'TOPRIGHT',4,0);scrollbar:SetValueStep(1)
 local y=0
 for _,item in ipairs(S.items)do
  local id=item.id
  if id~='automation'then
   local row=CreateFrame('Frame',nil,content);row:SetSize(328,25);row:SetPoint('TOPLEFT',content,'TOPLEFT',0,-y)
   y=y+26
   local choose=E.CreateFocusChoice(row,326,24,true)
   row.focus=choose;choose:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
   choose.title:SetWidth(248)
   if choose.title.SetWordWrap then choose.title:SetWordWrap(false)end
   if choose.SetHitRectInsets then choose:SetHitRectInsets(0,46,0,0)end
   choose:SetScript('OnClick',function()f.selectedItem=item;S.Refresh()end)
   tooltip(choose,item.note)
   row.check=E.CreateFocusToggle(row,choose)
   row.check:SetScript('OnClick',function()
    f.selectedItem=item
    result(S.SetEnabled(id,not S.Enabled(id)))
   end)
   f.rows[id]=row
  end
 end
 local range=math.max(0,y-viewport:GetHeight())
 content:SetHeight(math.max(y,viewport:GetHeight()));scrollbar:SetMinMaxValues(0,range);scrollbar:SetValue(0)
 scrollbar:SetScript('OnValueChanged',function(_,offset)viewport:SetVerticalScroll(offset)end)
 viewport:EnableMouseWheel(true);viewport:SetScript('OnMouseWheel',function(_,delta)
  scrollbar:SetValue(math.max(0,math.min(range,scrollbar:GetValue()-delta*52)))
 end)
 if range==0 then scrollbar:Hide()end
 f.configureFeature=W.button(f,'Configure',100,function()result(S.Configure(f.selectedItem.id))end)
 f.configureFeature:SetPoint('TOPLEFT',f,'TOPLEFT',380,-433)
 tooltip(f.configureFeature,'Open the selected feature settings in this draft.')
 f.arrangeFeature=W.button(f,'Preview in game',122,function()result(S.Preview(f.selectedItem.id))end)
 f.arrangeFeature:SetPoint('LEFT',f.configureFeature,'RIGHT',8,0)
 tooltip(f.arrangeFeature,'Show the selected feature in game and move it where supported.')
 f.inspectorTitle=W.heading(f,'',nil,380,-158,13)
 f.inspectorTitle:SetWidth(395)
 f.inspectorNote=W.text(f,'',380,-182,11,420);f.inspectorNote:SetHeight(38)
 if E.CreateConfigSample then
  f.sample=E.CreateConfigSample(f,420,117);f.sample.setupPreview=true;f.sample:SetPoint('TOPLEFT',f,'TOPLEFT',380,-224)
  if E.AttachConfigPreviewControls then f.inspector=E.AttachConfigPreviewControls(f.sample)end
 end
 f.inspectorState=W.text(f,'',380,-377,10,420);f.inspectorState:SetHeight(31)
 f.status=W.text(f,'',20,-575,10,784);f.status:SetHeight(20)
 f.cancel=W.button(f,'Cancel',nil,function()S.Cancel(true)end);f.cancel:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',20,16)
 f.configure=W.button(f,'Back to configuration',nil,function()E.OpenConfig()end);f.configure:SetPoint('BOTTOM',f,'BOTTOM',0,16)
 f.arrange=arrangeButton(f,144,'Show enabled frames together. Drag the outlined frames, compact XP, action bars and unified backpack before saving.')
 f.arrange:SetPoint('TOPRIGHT',f,'TOPRIGHT',-20,-14)
 f.finish=W.button(f,'Finish',nil,function()result(S.Finish())end);f.finish:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-20,16)
 f:SetScript('OnHide',function()
  -- UIParent/cinematics may hide a still-shown child. This is not dismissal.
  if f:IsShown()then return end
  if S.active and not S.closing then
   if S.autoWelcome and not S.WelcomeUIReady()then S.SuspendWelcome()else S.Cancel(true)end
  end
 end)
 f:Hide();E.CPA.RegisterEscapeWindow(f);return f
end
function S.Refresh()
 local f=S.window;if not f then return end
 local scale=math.min(E.GetConfigScale(),(UIParent:GetWidth()-24)/824,(UIParent:GetHeight()-24)/HEIGHT)
 f:SetScale(math.max(.1,scale));f.scope:SetChecked(S.shared)
 local draft=E.Profiles.draft
 enable(f.presetUndo,draft and draft.presetUndo and not InCombatLockdown())
 enable(f.automationOptions,not InCombatLockdown())
 if f.presetReview and f.presetReview:IsShown()then f.presetReview.Refresh()end
 f.draft:SetText(S.shared and'Shared profile - draft'or'Character profile - draft')
 f.status:SetText('Finish saves your choices. Cancel restores your previous settings.')
 for _,item in ipairs(S.items)do
  local row=f.rows[item.id]
  if row then
   local ok,message=S.Available(item.id)
   E.SetFocusToggle(row.check,S.Enabled(item.id));enable(row.check,(ok or S.Enabled(item.id))and not InCombatLockdown())
   tooltip(row.check,ok and ((S.Enabled(item.id)and 'Disable 'or'Enable ')..itemLabel(item)..' in this draft.')or message)
   if row.focus then E.SetFocusChoice(row.focus,itemLabel(item),moduleIcons[item.id],nil,f.selectedItem==item)end
  end
 end
 local selected=f.selectedItem;local available,message=S.Available(selected.id)
 f.inspectorTitle:SetText(itemLabel(selected))
 enable(f.configureFeature,available and not InCombatLockdown())
 if selected.preview then
  enable(f.arrangeFeature,available and S.Enabled(selected.id)and not InCombatLockdown());f.arrangeFeature:Show()
 else f.arrangeFeature:Hide()end
 local note=selected.note
 if selected.id=='resources'and E.ClassBaseline and E.ClassBaseline().combo then
  note=note..' Setup includes a native-style combo point bar for your class.'
 end
 f.inspectorNote:SetText(available and note or message)
 f.inspectorState:SetText(available and(S.Enabled(selected.id)and'Enabled in this draft.'or'Off in this draft.')or'Unavailable')
 if f.sample then
  local id,section=selected.id
  if id=='stormbar'or id=='general'or id=='dungeonLoot'or id=='itemrack'or id=='nearby'or id=='rings'or id=='mouseover'then section={id='setupExample',title=itemLabel(selected)}
  elseif id=='actionbars'then section={id='action_layout'};id='actionBars'
  elseif id=='experience'or id=='characterStats'then
   section={id=id=='experience'and'experience'or'characterSheet'};id='interface'
  elseif id=='auraRows'then section={title='Setup aura rows'};id='auras'
  elseif id=='auras'then section={title='Buff and proc tracker',id='tracker_procs'}end
  if available and E.HasConfigSample(id,section)then
   f.sample:Show()
   if f.inspector then
    local draft=E.Profiles and E.Profiles.draft
    E.DisplayConfigInspector(f.inspector,id,section,draft and draft.data)
   else E.RenderConfigSample(f.sample,id,section)end
  else
   if f.inspector then f.inspector:Hide()end
   f.sample:Hide()
  end
 end
 for kind,b in pairs(f.modes)do
  local value=S.ResourceDisplayMode(kind)or'off'
  b:SetText((kind=='timer'and'Bars' or'Icons')..' · '..value);enable(b,S.Enabled('resources')and not InCombatLockdown())
  if selected.id=='resources'then b:Show()else b:Hide()end
 end
 for _,preset in ipairs(S.presets)do
  local card=f.presets[preset.id]
  E.SetFocusChoice(card,preset.name,preset.icon,preset.summary,S.lastPreset==preset.id)
  enable(card,not InCombatLockdown())
 end
 enable(f.finish,not InCombatLockdown())
 enable(f.arrange,not InCombatLockdown())
end
function E.OpenSetup(automatic)
 if S.globalLayout then S.ShowPreviewBack(S.previewBack and S.previewBack.feature);return false end
 if automatic and not E.Profiles.SetupRequired()then return false end
 local ok,message=S.Begin();if not ok then return result(ok,message)end
 if not S.window then
  S.closing=true;build();S.closing=false
 end
 S.ClosePreviews()
 if S.previewMoved then S.previewMoved=nil;E.Profiles.ApplySetup()end
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
 S.Refresh();S.window:Show();return true
end
local function bindFromLayout()
 local I=E.Interface
 if not(I and I.CanStartQuickBind and I.CanStartQuickBind())or S.bindingLayout then return end
 local feature=S.layoutFeature
 S.ClosePreviews(true)
 S.bindingLayout=true
 local function closed(resume)
  if not S.bindingLayout then return end
  S.bindingLayout=nil
  if not S.active then return end
  if resume and not InCombatLockdown()then result(S.Arrange(feature))
  else S.Cancel(false)end
 end
 if not I.StartQuickBind(closed)then closed(true)end
end
local alignmentChoices={
 {value='left',label='Align left edges'}, {value='centerX',label='Center horizontally'},
 {value='right',label='Align right edges'}, {value='top',label='Align top edges'},
 {value='centerY',label='Center vertically'}, {value='bottom',label='Align bottom edges'},
}
local function attachmentName(link)
 return type(link)=='table'and type(link.target)=='string'and link.target or false
end
local function comboControls(panel,current)
 local N=E.NativeLayout
 local box=CreateFrame('Frame',nil,panel);box:SetSize(198,111)
 W.text(box,'Combo points',0,0,11,135)
 local function update()
  local value=S.MoverComboPoints()
  for _,choice in ipairs(N.ComboAnchorChoices(value.anchor))do
   if choice.value==(value.anchor or 'portrait')then box.anchor:SetText(choice.label);break end
  end
  box.x:SetText(string.format('%g',value.x or 0));box.y:SetText(string.format('%g',value.y or 0))
  box.hidden:SetChecked(value.hidden==true)
 end
 local function edit(key,value)
  local owner=current()
  if not S.CanEditTargetCombo(owner)then return false end
  local saved=S.MoverComboPoints()
  local nextValue={anchor=saved.anchor,x=saved.x,y=saved.y,hidden=saved.hidden}
  nextValue[key]=value
  if key=='anchor'and saved.anchor=='legacy'and value~='legacy'then nextValue.x,nextValue.y=0,0 end
  local ok,message=S.SetMoverComboPoints(owner,nextValue)
  if result(ok,message)then update();return true end
  return false
 end
 box.anchor=W.dropdown(box,'Portrait arc',198,function(self)
  local owner=current();if not S.CanEditTargetCombo(owner)then return end
  local value=S.MoverComboPoints()
  E.ResourceChoiceMenu(self,N.ComboAnchorChoices(value.anchor),value.anchor or 'portrait',function(anchor)
   if current()==owner then edit('anchor',anchor)end
  end)
 end)
 box.anchor:SetPoint('TOPLEFT',box,'TOPLEFT',0,-18)
 for index,key in ipairs({'x','y'})do
  local x=(index-1)*101
  W.text(box,key:upper()..' offset',x,-52,10,53)
  local input=W.editBox(box,43,21);box[key]=input
  input:SetPoint('TOPLEFT',box,'TOPLEFT',x+53,-48)
  E.UIControls.BindNumber(input,function(value)
   local limit=N.ComboOffsetLimit
   return edit(key,math.max(-limit,math.min(limit,value)))
  end,update)
 end
 box.hidden=W.checkbox(box,'Hide combo points',-79,false,function(value)edit('hidden',value)end)
 box.hidden.label:SetWidth(166)
 box.reset=W.button(box,'Reset',55,function()
  local owner=current()
  if S.CanEditTargetCombo(owner)and result(S.SetMoverComboPoints(owner,{}))then update()end
 end)
 box.reset:SetPoint('TOPRIGHT',box,'TOPRIGHT',0,4)
 box.Refresh=update
 return box
end
local function openLayoutTools(anchor)
 local h=S.ArrangementMover()
 if not h or not E.ResourceChoiceMenu then return end
 local panel=S.layoutTools
 if panel and panel:IsShown()then panel:Hide();return end
 local function current()return panel:IsShown()and panel.owner==S.ArrangementMover()and panel.owner end
 if not panel then
  panel=CreateFrame('Frame',nil,UIParent);S.layoutTools=panel
  panel:SetWidth(222);panel:SetFrameStrata('FULLSCREEN_DIALOG');panel:SetClampedToScreen(true)
  E.CPA.SetArrangementPanelAppearance(panel)
  E.CPA.ConfigureArrangementPanel(panel)
  panel.title=W.text(panel,'Layout options',12,-10,11,178)
  panel.referenceChoice=W.dropdown(panel,'Align to screen',198,function(self)
   local owner=current();if not owner then return end
   local choices={{value=false,label='Screen'}}
   for _,entry in ipairs(E.LayoutMoverChoices())do
    if entry.value~=owner and E.LayoutMoverRect(entry.value)then choices[#choices+1]=entry end
   end
   E.ResourceChoiceMenu(self,choices,panel.reference,function(frame)
    if current()~=owner then return end
    panel.reference=frame
    for _,entry in ipairs(choices)do if entry.value==frame then self:SetText('Align to '..entry.label);break end end
   end)
  end)
  panel.align=W.dropdown(panel,'Align edges or centers',198,function(self)
   local owner=current();if not owner then return end
   E.ResourceChoiceMenu(self,alignmentChoices,nil,function(axis)
    if current()==owner then result(S.AlignMover(owner,panel.reference,axis))end
   end)
  end)
  panel.attach=W.dropdown(panel,'Attach to frame',198,function(self)
   local owner=current();if not owner then return end
   local N=E.NativeLayout
   local target=attachmentName(S.MoverLayoutValue(owner).attachment)
   local choices={{value=false,label='Free position'}}
   for _,entry in ipairs(E.LayoutMoverChoices())do
    local name=entry.value.nativeName
    if name and N.CanAttach(owner.nativeName,name)and E.LayoutMoverRect(entry.value)then
     choices[#choices+1]={value=name,label=entry.label}
    end
   end
   E.ResourceChoiceMenu(self,choices,target,function(value)
    if current()~=owner then return end
    local ok,message=S.SetMoverAttachment(owner,value)
    if result(ok,message)then
     for _,entry in ipairs(choices)do
      if entry.value==value then self:SetText(value and 'Attached to '..entry.label or 'Attach to frame');break end
     end
    end
   end)
  end)
  panel.visibility=W.dropdown(panel,'Default visibility',198,function(self)
   local owner=current();if not owner then return end
   local N=E.NativeLayout
   E.ResourceChoiceMenu(self,N.VisibilityChoices(owner.nativeName)or{},S.MoverLayoutValue(owner).visibilityRule or false,function(rule)
    if current()~=owner then return end
    if result(S.SetMoverVisibilityRule(owner,rule))then self:SetText(N.VisibilityLabel(rule))end
   end)
  end)
  W.tip(panel.attach,'Keep the current spacing and follow the chosen Blizzard frame. Choose Free position to detach.')
  W.tip(panel.visibility,'Show this frame only under the selected condition. The frame still follows its normal availability and manual Hide setting.')
  panel:HookScript('OnHide',function()panel.owner,panel.reference=nil,nil end)
 end
 panel.owner=h
 panel.title:SetText(E.LayoutMoverTitle());panel.referenceChoice:SetText('Align to screen')
 local N=E.NativeLayout
 local canAttach=N and N.CanAttachFrame and N.CanAttachFrame(h.nativeName)
 local canSetVisibility=N and N.VisibilityChoices and N.VisibilityChoices(h.nativeName)
 local y=-32
 local function row(button,visible)
  if not visible then button:Hide();return end
  button:ClearAllPoints();button:SetPoint('TOP',panel,'TOP',0,y);button:Show()
  y=y-button:GetHeight()-5
 end
 row(panel.referenceChoice,h.nudge);row(panel.align,h.nudge)
 if canAttach or canSetVisibility then
  local value=S.MoverLayoutValue(h)
  local target=attachmentName(value.attachment)
  local targetLabel=target
  if target then
   for _,entry in ipairs(E.LayoutMoverChoices())do
    if entry.value.nativeName==target then targetLabel=entry.label;break end
   end
  end
  panel.attach:SetText(target and 'Attached to '..targetLabel or 'Attach to frame')
  panel.visibility:SetText(N.VisibilityLabel(value.visibilityRule))
 end
 row(panel.attach,canAttach);row(panel.visibility,canSetVisibility)
 if S.CanEditTargetCombo and S.CanEditTargetCombo(h)then
  panel.combo=panel.combo or comboControls(panel,current)
  panel.combo.Refresh()
  row(panel.combo,true)
 elseif panel.combo then panel.combo:Hide()end
 panel:SetHeight(-y+7);panel:SetScale(E.GetConfigScale())
 if not panel.userPlaced then panel:ClearAllPoints();panel:SetPoint('TOPRIGHT',anchor,'BOTTOMRIGHT',0,-5)end
 E.CPA.ShowArrangementPanel(panel,h)
end
function S.RefreshLayoutTools()
 local f=S.previewBack
 if not f or not f.layoutOptions then return end
 local h=S.ArrangementMover()
 local N=E.NativeLayout
 local show=h and (h.nudge or N and N.VisibilityChoices and N.VisibilityChoices(h.nativeName))
 if show then
  f.layoutSelection:SetText(E.LayoutMoverTitle())
  if S.focused then f.layoutSelection:Hide()else f.layoutSelection:Show()end
  f.layoutOptions:Show()
 else f.layoutSelection:Hide();f.layoutOptions:Hide()end
 f:SetHeight(show and 84 or S.layoutEditing and 57 or 32)
 local offset=show and 32 or 5
 if f.focusButton then
  f.focusButton:ClearAllPoints();f.focusButton:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-6,offset)
 end
 f.focusName:ClearAllPoints();f.focusName:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',9,offset)
end
function S.ShowPreviewBack(id)
 if S.bindingLayout then return end
 hideChooser()
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
 if not S.previewBack then
  local f=CreateFrame('Frame',nil,UIParent);S.previewBack=f;f:SetWidth(TOOLBAR_WIDTH);f:SetPoint('TOP',UIParent,'TOP',0,-16);f:SetFrameStrata('FULLSCREEN_DIALOG')
  E.CPA.SetArrangementPanelAppearance(f)
  E.CPA.RegisterEscapeWindow(f,function(self)
   if S.LeaveFocus and S.LeaveFocus()then return end
   if S.active then S.Cancel(false)else self:Hide()end
  end)
  local back=W.button(f,'Back to setup',104,function()if S.globalLayout then result(S.Finish())else E.OpenSetup()end end);f.back=back
  back:SetSize(104,22)
  f.bind=W.button(f,'Bind mode',78,bindFromLayout)
  W.tip(f.bind,'Hover a slot and press a key to bind it. Done returns to the layout you were editing.')
  f.addBar=W.button(f,'Add bar',70,function(self)
   local I=E.Interface
   local choices=I.ActionBarAddChoices()
   if not choices or #choices==0 then return end
   E.ResourceChoiceMenu(self,choices,nil,function(page)
    I.AddActionBar(page)
    S.ShowPreviewBack(f.feature)
   end)
  end)
  W.tip(f.addBar,'Show an action bar and reveal its drag handle.')
  f.settings=W.button(f,'Configure',90,function()result(S.Configure(f.feature))end)
  f.cancel=W.button(f,'Cancel',64,function()S.Cancel(false);E.OpenConfig()end)
  f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
  f:SetScript('OnDragStart',function(self)self:StartMoving()end)
  local function stop(self)self:StopMovingOrSizing()end
  f:SetScript('OnDragStop',stop);f:HookScript('OnHide',stop)
  for i=0,2 do
   local line=f:CreateTexture(nil,'ARTWORK')
   line:SetTexture(.64,.71,.77,.85);line:SetSize(10,1);line:SetPoint('TOPLEFT',f,'TOPLEFT',9,-13-i*3)
  end
  f.help=CreateFrame('Button',nil,f)
  f.help:SetSize(20,22);f.help:SetPoint('TOPRIGHT',f,'TOPRIGHT',-4,-5)
  f.help:SetNormalFontObject(GameFontNormal);f.help:SetHighlightFontObject(GameFontHighlight);f.help:SetText('?')
  f.focusName=W.dropdown(f,'Choose frame',282,function(anchor)
   E.ResourceChoiceMenu(anchor,E.LayoutMoverChoices(),E.GetSelectedLayoutMover(),function(frame)
    if S.focused and frame:IsVisible()and not InCombatLockdown()then E.SelectLayoutMover(frame)end
   end)
  end)
  f.focusName:SetHeight(22);f.focusName:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',9,5);f.focusName:Hide()
  W.tip(f.focusName,'Switch frames without leaving focus. Use arrows to move, or Shift and arrows for ten pixels.')
  f.moveHint=W.text(f,'Alt-click to focus   ·   Arrows to move',12,-34,11,278)
  f.moveHint:Hide()
  f.layoutSelection=W.text(f,'',12,-65,11,224)
  if f.layoutSelection.SetWordWrap then f.layoutSelection:SetWordWrap(false)end
  f.layoutOptions=W.button(f,'Layout options',116,openLayoutTools)
  f.layoutOptions:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-6,5)
  f.filters={}
  for _,entry in ipairs({{'storm','Storm UI'},{'groupFrames','Groups'},{'combatText','Combat text'},{'native','Blizzard'}})do
   local tab=CreateFrame('Button',nil,f)
   tab.scope=entry[1];tab:SetNormalFontObject(GameFontHighlightSmall);tab:SetText(entry[2])
   tab:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
   tab.line=tab:CreateTexture(nil,'ARTWORK');tab.line:SetTexture(1,.77,.28,1)
   tab.line:SetPoint('BOTTOMLEFT',tab,'BOTTOMLEFT',5,0);tab.line:SetPoint('BOTTOMRIGHT',tab,'BOTTOMRIGHT',-5,0);tab.line:SetHeight(2)
   tab:SetScript('OnClick',function(self)S.SetArrangementFilter(self.scope)end)
   f.filters[#f.filters+1]=tab
  end
 end
 local toolbar=S.previewBack
 if E.StormBar and E.StormBar.PositionToolbar then E.StormBar.PositionToolbar()end
 toolbar.feature=id
 toolbar.back:SetText(S.globalLayout and'Lock layout'or'Back to setup')
 local I=E.Interface
 local bind=(S.layoutOverview or S.editingActions or S.editingGearRack)and I and I.CanStartQuickBind and I.CanStartQuickBind()
 local choices=S.editingActions and I and I.ActionBarAddChoices and I.ActionBarAddChoices()
 local right=S.globalLayout and toolbar.cancel or id and toolbar.settings
 local width=toolbar.back:GetWidth()
 local last=toolbar.back
 local function place(button,visible)
  if not visible then button:Hide();return end
  button:ClearAllPoints();button:SetPoint('LEFT',last,'RIGHT',4,0);button:SetHeight(22);button:Show()
  last=button;width=width+4+button:GetWidth()
 end
 place(toolbar.bind,bind)
 place(toolbar.addBar,choices)
 if choices then enable(toolbar.addBar,#choices>0)end
 place(toolbar.cancel,right==toolbar.cancel)
 place(toolbar.settings,right==toolbar.settings)
 toolbar.back:ClearAllPoints();toolbar.back:SetPoint('TOPLEFT',toolbar,'TOPLEFT',(TOOLBAR_WIDTH-width)/2,-5)
 local count=0
 for _,tab in ipairs(toolbar.filters)do
  local available=(tab.scope~='groupFrames'or E.GroupFramesLoader and E.GroupFramesLoader.Available())
   and (tab.scope~='combatText'or E.CombatTextLoader and S.Enabled('combatText'))
  if S.layoutOverview and available then tab:Show();count=count+1 else tab:Hide()end
 end
 local x=6
 for _,tab in ipairs(toolbar.filters)do
  if tab:IsShown()then
   local active=tab.scope==(S.arrangementScope or 'storm')
   local span=(TOOLBAR_WIDTH-92)/count
   tab:ClearAllPoints();tab:SetSize(span,22);tab:SetPoint('TOPLEFT',toolbar,'TOPLEFT',x,-29)
   tab:SetNormalFontObject(active and GameFontNormalSmall or GameFontHighlightSmall)
   if active then tab.line:Show()else tab.line:Hide()end
   x=x+span
  end
 end
 if S.layoutEditing and not S.layoutOverview then
  toolbar.moveHint:Show()
 else toolbar.moveHint:Hide()end
 toolbar.focusName:Hide()
 if S.focused and S.RefreshFocus then S.RefreshFocus()end
 S.RefreshLayoutTools()
 W.tip(toolbar.help,S.layoutEditing and 'Select a frame for layout options. Alt-click to focus. Arrows move one pixel, Shift moves ten. Drag the grip to move this toolbar. Drag a frame to move it, scroll to scale, or drag a corner to resize. Click for settings, right-click to show or hide. Hold Shift when dropping to skip snapping.'
  or id=='healing'and'Healing and absorb overlays use your draft colors.'
  or id=='bags'and'Drag to move. Scroll to scale. Drag the corner to change columns.'
  or id=='characterStats'and'The live stats panel docks to your character sheet.'
  or'Drag to move. Scroll to scale. Corner handles adjust size or rows.')
 toolbar:SetScale(math.min(E.GetConfigScale(),(UIParent:GetWidth()-24)/TOOLBAR_WIDTH));toolbar:Show()
end
function S.ShowFeatureSample(id,module,section)
 local sample=S.featureSample
 if not sample then
  sample=E.CreateConfigSample(UIParent,420,117);S.featureSample=sample
  sample:SetPoint('CENTER',UIParent,'CENTER',0,24);sample:SetFrameStrata('DIALOG')
 end
 sample:SetScale(E.GetConfigScale());E.RenderConfigSample(sample,module,section)
 sample:Show();S.ShowPreviewBack(id)
 return true
end
local beforeOpen=E.OpenConfig
E.OpenConfig=function(...)
 if S.globalLayout then S.ShowPreviewBack(S.previewBack and S.previewBack.feature);return false end
 if S.active and S.previewBack and S.previewBack:IsShown()then
  S.ClosePreviews()
  if S.previewMoved then S.previewMoved=nil;E.Profiles.ApplySetup()end
 end
 beforeOpen(...)
 local f=E.configWindow;local page=f and f.pages[1]
 if page and not page.setup then
  local capture=page.searchCapture;page.searchCapture=page.profileSearchGroup or capture
  page.setup=W.button(page,'Module setup...',nil,function()E.OpenSetup()end);page.setup:SetPoint('TOPLEFT',page,'TOPLEFT',258,-90)
  W.tip(page.setup,'Opens the module chooser for the active profile. Finish applies the choices; Cancel restores the previous configuration.')
  page.searchCapture=capture
 end
 if f and not f.setupReturn then
  f.setupReturn=W.button(f,'Back to setup',100,function()E.OpenSetup()end);f.setupReturn:SetPoint('TOPLEFT',f,'TOPLEFT',178,-12);W.font(f.setupReturn:GetFontString(),10)
  f.arrange=arrangeButton(f,132,'Unlocks enabled layouts and shows placement samples. Lock layout saves changes. Cancel restores the previous layout.')
  f.arrange:SetPoint('RIGHT',f.reload,'LEFT',-8,0)
  if InCombatLockdown()then f.arrange:Disable()end
  local previous=f:GetScript('OnHide')
  f:SetScript('OnHide',function(...)
   if previous then previous(...)end
   if f:IsShown()then return end
   if S.active and not S.closing then E.OpenSetup()end
  end)
 end
 if S.active and f then
  hideChooser();if S.previewBack then S.previewBack:Hide()end
  f.setupReturn:Show();f.reload:Disable()
 elseif f then f.setupReturn:Hide()end
end
end

end)()
-- Shared search over configuration descriptors.
-- no timers, saved filter state, profile writes or permanent section expansion.
do
local E=EpochModsStormscion;local U=E.ResourceConfigUI
if not U then return end
local controls=E.UIControls
local S={query=''};E.ConfigSearch=S
local function normalize(value)
 return tostring(value or''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):lower():gsub('[^%w]+',' '):gsub('^%s+',''):gsub('%s+$','')
end
local function oneEdit(a,b)
 local na,nb=#a,#b;if math.abs(na-nb)>1 then return false end
 local i,j,used=1,1,false
 while i<=na and j<=nb do
  if a:byte(i)==b:byte(j)then i=i+1;j=j+1
  else
   if used then return false end;used=true
   if na==nb and a:byte(i)==b:byte(j+1)and a:byte(i+1)==b:byte(j)then i=i+2;j=j+2
   elseif na>nb then i=i+1 elseif nb>na then j=j+1 else i=i+1;j=j+1 end
  end
 end
 return not used or(i>na and j>nb)
end
local function subsequence(query,word)
 if #word<#query or #word-#query>math.floor(#query*.65)then return false end
 local at=1
 for i=1,#word do if word:byte(i)==query:byte(at)then at=at+1;if at>#query then return true end end end
 return false
end
local function favoriteID(group,entry)
 if not entry.searchID then
  entry.searchID=entry.settingID or table.concat({group.module or group.title,entry.detail or '',entry.label},'/')
 end
 return entry.searchID
end
-- Store destination IDs only. History lasts for this login, outside saved profiles.
local recent,back={}
local function visit(group,entry)
 local id=favoriteID(group,entry)
 for i=1,#recent do if recent[i]==id then table.remove(recent,i);break end end
 table.insert(recent,1,id)
 recent[13]=nil
end
function S.VisitModule(route)visit(route,{label=route.title})end
local function favorite(group,entry)
 local db=EpochModsStormscionDB
 local saved=db and db.favoriteSettings
 if not saved then return end
 if saved[favoriteID(group,entry)]then return true end
 if entry.previousFavorites then
  for _,id in ipairs(entry.previousFavorites)do if saved[id]then return true end end
 end
end
function S.ToggleFavorite(group,entry)
 local db=EpochModsStormscionDB
 if not db or not entry then return end
 db.favoriteSettings=db.favoriteSettings or {}
 db.favoriteSettings[favoriteID(group,entry)]=not favorite(group,entry)or nil
 if entry.previousFavorites then
  for _,id in ipairs(entry.previousFavorites)do db.favoriteSettings[id]=nil end
 end
 S.RefreshResults()
end
local aliases={dots={'debuffs'},aggro={'threat'},oom={'mana'},ah={'auction'},hp={'health'},mp={'mana'},fsr={'five','second'},pws={'shield'},sweep={'swipe'},shading={'swipe'}}
local function tokens(query)
 local words={}
 for word in query:gmatch('%S+')do words[#words+1]=word end
 return words
end
-- Settings repeat the same module names and help text. Cache both hits and
-- misses for this render only, so previous queries never accumulate.
local function fuzzy(token,text,cache)
 if #token<3 then return false end
 local results=cache and cache[token]
 if cache and not results then results={};cache[token]=results end
 for word in text:gmatch('%S+')do
  local found=results and results[word]
  if found==nil then
   found=subsequence(token,word)or(#token>=4 and oneEdit(token,word))
   if results then results[word]=found end
  end
  if found then return true end
 end
 return false
end
local function match(words,entry,cache)
 local text=entry.search
 for _,token in ipairs(words)do
  local found=text:find(token,1,true)
  if not found and aliases[token]then
   if not match(aliases[token],entry,cache)then return false end
  elseif not found then
   entry.compact=entry.compact or text:gsub(' ','')
   if not entry.compact:find(token,1,true)and not fuzzy(token,text,cache)then return false end
  end
 end
 return true
end
function S.Match(query,text)return match(tokens(normalize(query)),{search=normalize(text)})end
function S.Invalidate()S.index=nil end
local function fieldText(module,field,title)
 local help=E.ConfigTooltip and E.ConfigTooltip(module,field,true)or field.tooltip
 if type(help)=='function'then
  local ok,value=pcall(help)
  help=ok and value
 end
 local text=(title or'')..' '..(field.label or'')..' '..(field.key or'')..' '..(type(help)=='string'and help or'')
 for _,label in pairs(field.options or{})do if type(label)=='string'then text=text..' '..label end end
 return text
end
function S.UpdateVisibility()
 local f=E.configWindow
 if f and f.search then f.search:Show()end
end
local function addFields(group,module,section,fields)
 local title=E.ConfigSectionLabel and E.ConfigSectionLabel(module,section)or section.title
 local searchTitle=title==section.title and title or title..' '..section.title
 if section.searchText then
  group.entries[#group.entries+1]={section=section.id or section.title,detail=group.title,label=title,
   sectionVisible=section.visible,search=normalize(group.category..' '..group.title..' '..searchTitle..' '..section.searchText)}
 end
 for _,field in ipairs(fields or{})do
  if field.label and field.type~='readout'and field.type~='separator'then
   local owner=field.module or module
   local aliases=type(field.aliases)=='table'and table.concat(field.aliases,' ')or field.aliases or''
   local key=field.settingID or field.key and owner..':'..field.key
   group.entries[#group.entries+1]={section=section.id or section.title,detail=title,label=field.label,
    editor=section.editorOnly or section.searchOnly or section.toolbar,owner=owner,key=field.key,settingID=key,
    aliases=normalize(aliases),field=field,sectionVisible=section.visible,
    search=normalize(group.category..' '..group.title..' '..fieldText(owner,field,searchTitle)..' '..aliases)}
  end
 end
end
local function buildIndex(f)
 local groups={}
 for _,route in ipairs(E.ConfigNavigationOrder)do
  local group={module=route.module,title=route.title,category=route.category,context=normalize(route.category),entries={}}
  local schema=E.CPA and E.CPA.schemas and E.CPA.schemas[route.module]
  local master=E.ConfigHasModuleToggle(route.module)
  if route.module=='general'or schema and not schema.planned then
   local aliases=normalize(route.aliases)
   group.entries[1]={
    destination=true,label=route.title,aliases=aliases,category=group.context,master=master,
    search=normalize(table.concat({route.title,route.category,aliases,route.description or '',master and 'module modules'or ''},' ')),
   }
   if route.module=='general'then
    for _,section in ipairs(f.pages[1].searchGroups or{})do
     local words={group.category,'General',section.title,section.searchText or ''}
     for _,control in ipairs(section.controls or{})do
      local label=control.uiLabel or (control.GetText and control:GetText())
      if type(label)=='string'then words[#words+1]=label end
      if type(control.tooltipText)=='string'then words[#words+1]=control.tooltipText end
     end
     group.entries[#group.entries+1]={label=section.title,detail='General',section=section.title,
      previousFavorites=section.previousFavorites,search=normalize(table.concat(words,' '))}
    end
   else
    local indexed={}
    for _,block in ipairs(f.pages[route.index].blocks or{})do
     indexed[block.id or block.title]=true
     if not block.retired then addFields(group,route.module,block,block.fields)end
    end
    for _,section in ipairs(schema.sections or{})do
     if not indexed[section.id or section.title]then addFields(group,route.module,section,section.fields)end
    end
   end
   groups[#groups+1]=group
  end
 end
 return groups
end
local function highlight(f,page,key,owner,details)
 if not key then return end
 if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
 for _,row in ipairs(page.controls or{})do
  if row.field and row.field.key==key and (not owner or not row.module or row.module==owner)and row:IsShown()then
   if not row.searchGlow then
    row.searchGlow=row:CreateTexture(nil,'BACKGROUND')
    row.searchGlow:SetAllPoints(row);row.searchGlow:SetTexture([[Interface\Buttons\WHITE8X8]])
    row.searchGlow:SetVertexColor(.95,.75,.37,.17)
   end
   f.searchGlow=row.searchGlow;row.searchGlow:Show()
   local _,_,_,_,y=row:GetPoint()
   if details and details.dock then
    local _,_,_,_,dockY=details.dock:GetPoint()
    local _,_,_,_,detailY=details:GetPoint()
    f.ScrollTo(math.max(0,-(dockY or 0)-(detailY or 0)-(y or 0)+15))
   elseif details then details.SetScroll(math.max(0,-(y or 0)-10))
   elseif y then f.ScrollTo(math.max(0,-y-55))end
   return
  end
 end
end
local pendingInspectorPage
local function clearPendingInspector()
 if not pendingInspectorPage then return end
 pendingInspectorPage.pendingInspector=nil
 pendingInspectorPage.searchPrerequisite:Hide()
 pendingInspectorPage=nil
end
function S.OpenDestination(module,section,key,owner)
 local f=E.configWindow
 if not(section and E.SelectConfigSection and E.SelectConfigSection(module,section))then
  E.SelectConfigPage(module)
 end
 highlight(f,f.pages[f.selectedTab],key,owner)
end
local function activate(group,entry)
 local f=E.configWindow
 if not entry then return end
 back={query=f.search:GetText(),offset=f.scrollOffset,id=favoriteID(group,entry)}
 visit(group,entry)
 clearPendingInspector()
 f.search:SetText('');S.SetQuery('');f.search:ClearFocus()
 if group.module=='stormbar'and entry.field and entry.field.destination then
  E.StormBar.OpenDestination(entry.field.destination)
  return
 elseif group.module=='general'then
  E.SelectConfigPage('general')
  local page=f.pages[1]
  for i,section in ipairs(page.searchGroups or{})do
   if section.title==entry.section and page.generalFocus then
    page.generalFocus.selected=i
    E.LayoutGeneralFocus(page,false)
    break
   end
  end
 elseif group.module=='resources'and entry.editor and E.OpenResourceDetails then
  E.SelectConfigPage('resources')
  local lane=entry.section:match('^lane_(.+)')
  local page=f.pages[f.selectedTab]
  local function openInspector()
   pendingInspectorPage=nil
   local details=E.OpenResourceDetails(lane and'lane'or'meter',lane or entry.section)
   if details then highlight(f,details.current,entry.key,entry.owner,details)end
  end
  if E.ModuleEnabled('resources')then openInspector()
  else
   page.pendingInspector=openInspector
   if not page.searchPrerequisite then
    page.searchPrerequisite=U.Text(page,'',8,-24,9,690)
    controls.TextTone(page.searchPrerequisite,'accent',{.86,.72,.45})
   end
   pendingInspectorPage=page
   page.searchPrerequisite:SetText('Enable Resources to open '..(entry.detail or entry.label)..'.');page.searchPrerequisite:Show()
  end
  return
 else
  return S.OpenDestination(group.module,entry.section,entry.key,entry.owner)
 end
 highlight(f,f.pages[f.selectedTab],entry.key,entry.owner)
end
local function score(entry,words,query,cache)
 local label=entry.normalLabel or normalize(entry.label)
 entry.normalLabel=label
 if entry.destination and (label==query or entry.category==query
     or (' '..entry.aliases..' '):find(' '..query..' ',1,true)
     or entry.master and (query=='module'or query=='modules'))then return 6 end
 if label==query then return 5 end
 local position=label:find(query,1,true)
 if position==1 then return 4 end
 if entry.aliases and entry.aliases:find(query,1,true)then return 3 end
 if position then return 2 end
 entry.labelIndex=entry.labelIndex or {search=label}
 if match(words,entry.labelIndex,cache)then return 2 end
 if match(words,entry,cache)then return 1 end
end
local function resultRow(panel)
 local row=CreateFrame('Button',nil,panel)
 local width,height=panel:GetWidth()-24,26
 local labelX,contextX=32,math.floor(width*.46)
 local white=[[Interface\Buttons\WHITE8X8]]
 row:SetSize(width,height)
 local background=row:CreateTexture(nil,'BACKGROUND')
 background:SetAllPoints(row);background:SetTexture(white)
 controls.ThemeColor(background,'SetVertexColor',{.12,.17,.21,.52},{.06,.10,.14,1})
 row.cursor=row:CreateTexture(nil,'ARTWORK')
 row.cursor:SetTexture(white);row.cursor:SetSize(3,height-4);row.cursor:SetPoint('LEFT',row,'LEFT',2,0)
 controls.ThemeColor(row.cursor,'SetVertexColor',{1,.78,.32,1},{1,.94,.62,1})
 row.cursor:Hide()
 if row.SetHighlightTexture then
  local hover=row:CreateTexture(nil,'HIGHLIGHT')
  hover:SetAllPoints(row);hover:SetTexture(white)
  hover:SetVertexColor(.70,.82,.96,.14);row:SetHighlightTexture(hover)
 end
 row.moduleMark=row:CreateTexture(nil,'ARTWORK')
 row.moduleMark:SetSize(12,12);row.moduleMark:SetPoint('LEFT',row,'LEFT',11,0)
 row.label=U.Text(row,'',labelX,0,11,contextX-labelX-14)
 row.section=U.Text(row,'',contextX,0,10,width-contextX-10)
 for _,label in ipairs({row.label,row.section})do
  label:SetHeight(height);label:SetJustifyV('MIDDLE')
  if label.SetWordWrap then label:SetWordWrap(false)end
 end
 row:RegisterForClicks('LeftButtonUp','RightButtonUp')
 row:SetScript('OnClick',function(self,button)
  if button=='RightButton'then S.ToggleFavorite(self.group,self.entry)else activate(self.group,self.entry)end
 end)
 return row
end
local function render(f)
 local panel=f.searchResults
 if not panel then
  panel=CreateFrame('Frame',nil,f.content);panel:SetPoint('TOPLEFT',f.content,'TOPLEFT');panel:SetWidth(f.scroll:GetWidth())
  panel.rows={}
  panel.empty=U.Text(panel,'No matching settings.',12,-12,12,690)
  f.searchResults=panel
 end
 local words=tokens(S.query)
 local matches,bestBySetting,cache={},{},{}
 local starred=S.query=='favorites'or S.query=='favourites'or S.query=='starred'
 local recency
 if S.query=='recent'then
  recency={}
  for i,id in ipairs(recent)do recency[id]=13-i end
 end
 local modulesOnly=S.query=='module'or S.query=='modules'
 local contextOnly=false
 for _,group in ipairs(S.index)do
  if group.context==S.query then contextOnly=true;break end
 end
 for _,group in ipairs(S.index)do
  local status=E.ConfigModuleStatus(group.module)
  for _,entry in ipairs(group.entries)do
   local include=not modulesOnly and not contextOnly
     or entry.destination and (modulesOnly and entry.master or contextOnly and group.context==S.query)
   local weight
   if recency then weight=recency[favoriteID(group,entry)]
   elseif starred then weight=favorite(group,entry)and 1
   elseif include then weight=score(entry,words,S.query,cache)end
   if weight and (not entry.sectionVisible or entry.sectionVisible())
     and E.ConfigFieldVisible(entry.owner or group.module,entry.field)then
    local result={group=group,entry=entry,score=weight,status=status,order=#matches+1}
    matches[#matches+1]=result
    local id=entry.settingID
    if id then
     local previous=bestBySetting[id]
     if not previous or weight>previous.score or weight==previous.score
       and group.module==entry.owner and previous.group.module~=entry.owner then bestBySetting[id]=result end
    end
   end
  end
 end
 table.sort(matches,function(a,b)
  if a.score~=b.score then return a.score>b.score end
  return a.order<b.order
 end)
 local step=E.ConfigCompact and E.ConfigCompact() and 26 or 28
 local items={}
 for _,result in ipairs(matches)do
  local id=result.entry.settingID
  if not id or bestBySetting[id]==result then items[#items+1]=result end
 end
 panel.items,panel.step,panel.selected=items,step,1
 panel.first=nil
 if #items==0 then
  panel.empty:SetText(starred and 'No favorites yet. Right-click a search result to save it here.'
   or recency and 'Open a module or a search result to find it here during this session.'
   or 'No matching settings. Try a shorter search such as bags, aggro or mana.')
  panel.empty:Show()
 else panel.empty:Hide()end
 local height=math.max(f.scroll:GetHeight(),#items*step+12)
 f.pages[f.selectedTab]:Hide()
 panel:SetHeight(height);panel:Show();f.content:SetHeight(height);f.UpdateScrollRange();f.ScrollTo(0)
 S.PaintVisible(0)
end
-- Only allocate and bind the visible part of a long result set.
function S.PaintVisible(offset,force)
 local f=E.configWindow
 local panel=f.searchResults
 local items,step=panel.items,panel.step
 if not items then return end
 -- A 26-unit row can be completely clipped while its trailing gap is
 -- still on screen. Enter must never activate that hidden row.
 local first=math.max(1,math.floor((offset-6-26)/step)+2)
 if #items>0 then
  local top=6+(panel.selected-1)*step
  if top+26<=offset or top>=offset+f.scroll:GetHeight() then
   panel.selected=math.min(#items,first)
   force=true
  end
 end
 if not force and panel.first==first then return end
 if E.HideConfigTooltip then E.HideConfigTooltip()end
 panel.first=first
 local count=0
 for i=first,math.min(#items,first+math.ceil(f.scroll:GetHeight()/step)+1)do
   local result=items[i]
   local group,entry=result.group,result.entry
   count=count+1
   local row=panel.rows[count]
   if not row then
    row=resultRow(panel)
    panel.rows[count]=row
   end
   local breadcrumb=group.category
   if not entry.destination then
    breadcrumb=breadcrumb..' / '..group.title
    if entry.detail and entry.detail~=group.title then breadcrumb=breadcrumb..' / '..entry.detail end
   end
   local status,off=result.status,result.status=='Off'
   local state=(entry.destination or off)and status
   if entry.field and entry.field.replacement then
    state=E.StormBar.ReplacementState(entry.key).status
    row.replacementStatus=state
   else row.replacementStatus=nil end
   row.group,row.entry=group,entry
   local saved=favorite(group,entry)
   row.label:SetText((saved and '|cffffcc44*|r 'or '')..entry.label)
   if row.cursor then
    if i==panel.selected then row.cursor:Show()else row.cursor:Hide()end
   end
   if entry.destination then controls.TextTone(row.label,'accent',{.95,.86,.66})
   else controls.TextTone(row.label,'ink',{.90,.91,.92})end
   E.PaintConfigModuleIcon(row.moduleMark,entry.destination and status)
   row.section:SetText(breadcrumb..(state and ' · '..state or ''))
   controls.TextTone(row.section,off and 'accent'or'muted',off and {.80,.68,.51}or{.66,.72,.79})
   local help=entry.label..'\n'..breadcrumb
   if state then help=help..' · '..state end
   U.Tip(row,help..'\nRight-click to '..(saved and 'remove from'or 'add to')..' favorites.')
   row:ClearAllPoints();row:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-6-(i-1)*step);row:Show()
 end
 for i=count+1,#panel.rows do local row=panel.rows[i];row.entry=nil;row.group=nil;row:Hide()end
end
local function moveSelection(direction)
 local f=E.configWindow
 local panel=f.searchResults
 if not panel or not panel.items or #panel.items==0 then return end
 panel.selected=(panel.selected-1+direction)%#panel.items+1
 local top=6+(panel.selected-1)*panel.step
 local offset=f.scrollOffset or 0
 local height=f.scroll:GetHeight()
 if top<offset then offset=math.max(0,top-6)
 elseif top+26>offset+height then offset=top+32-height end
 f.ScrollTo(offset)
 S.PaintVisible(offset,true)
end
local function restoreSelection(f,id,offset)
 local panel=f.searchResults
 if not panel or not panel.items then return end
 if id then
  for i,result in ipairs(panel.items)do
   if favoriteID(result.group,result.entry)==id then panel.selected=i;break end
  end
 end
 f.ScrollTo(offset or 0)
 S.PaintVisible(f.scrollOffset or 0,true)
end
local function restoreResults()
 if not back then return end
 local saved=back
 back=nil
 local f=E.configWindow
 f.search:SetText(saved.query)
 restoreSelection(f,saved.id,saved.offset)
 f.search:SetFocus();f.search:HighlightText()
end
function S.RefreshResults()
 local f=E.configWindow
 if not f or S.query==''then return end
 local offset=f.scrollOffset
 local panel=f.searchResults
 local selected=panel and panel.items and panel.items[panel.selected]
 local id=selected and favoriteID(selected.group,selected.entry)
 S.index=S.index or buildIndex(f);render(f)
 restoreSelection(f,id,offset)
end
function S.RefreshReplacements()
 local f=E.configWindow
 if S.query=='' or not f or not f.searchResults then return end
 for _,row in ipairs(f.searchResults.rows)do
  if row.entry and row.replacementStatus and row.replacementStatus~=E.StormBar.ReplacementState(row.entry.key).status then
   S.RefreshResults();return
  end
 end
end
function S.SetQuery(query)
 local f=E.configWindow
 local value=normalize(tostring(query or''):sub(1,80))
 if not f or value==S.query then return end
 local page=f.pages[f.selectedTab]
 if S.query==''then page.scrollPosition=f.scrollOffset end
 S.query=value
 if f.searchBack then
  if back and value==''then f.searchBack:Show()else f.searchBack:Hide()end
 end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if value~=''then
  if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
  S.index=S.index or buildIndex(f);render(f)
 else
  local panel=f.searchResults
  if panel then
   panel.items=nil;panel:Hide()
   for _,row in ipairs(panel.rows)do row.entry=nil;row.group=nil end
  end
  S.index=nil
  page:Show();f.content:SetHeight(page.contentHeight);f.UpdateScrollRange();f.ScrollTo(page.scrollPosition or 0)
  if E.RefreshTooltipConfigSample then E.RefreshTooltipConfigSample(page)end
 end
end
local function attach()
 local f=E.configWindow;if not f or f.search then return end
 if E.LayoutGeneralFocus then E.LayoutGeneralFocus(f.pages[1],false)end
 local edit=U.EditBox(f,174,24);f.search=edit;edit.uiRole='search';edit:SetPoint('TOPLEFT',f,'TOPLEFT',315,-12)
 edit:SetTextInsets(6,24,0,0);if edit.SetMaxLetters then edit:SetMaxLetters(80)end
 local placeholder=U.Text(edit,'',6,0,10,144)
 placeholder:ClearAllPoints();placeholder:SetPoint('LEFT',edit,'LEFT',6,0);placeholder:SetHeight(20);placeholder:SetJustifyV('MIDDLE')
 controls.TextTone(placeholder,'muted')
 local clear=CreateFrame('Button',nil,edit);clear:SetSize(20,20);clear:SetPoint('RIGHT',edit,'RIGHT',-2,0)
 local label=clear:CreateFontString(nil,'ARTWORK');U.Font(label,11);label:SetPoint('CENTER');label:SetText('x')
 edit.clear=clear
 U.Tip(edit,'Tab or Shift+Tab selects a result. Enter opens it. Escape clears the search.\nRight-click a result to save it in Favorites.')
 local function shortcut(label,query,width,x,hint)
  local b=U.Button(f,label,width,function()
   if S.query==query then edit:SetText('');edit:ClearFocus()
   else edit:SetText(query);edit:SetFocus();edit:HighlightText()end
  end)
  b:SetPoint('LEFT',edit,'RIGHT',x,0)
  U.Tip(b,hint)
  return b
 end
 f.searchFavorites=shortcut('Favorites','favorites',76,6,'Show saved settings. Right-click a result to add or remove it.')
 f.searchRecent=shortcut('Recent','recent',62,86,'Show the last 12 modules and search results opened this session.')
 if U.IconButton then
  f.searchBack=U.IconButton(f,'Return to the previous search results','left',restoreResults,24,24)
  f.searchBack:SetPoint('RIGHT',edit,'LEFT',-6,0);f.searchBack:Hide()
 end
 edit:SetScript('OnTabPressed',function()moveSelection(IsShiftKeyDown and IsShiftKeyDown()and -1 or 1)end)
 E.UISearch.Attach(edit,{placeholder='Search all settings',hint=placeholder,clear=clear,onChange=S.SetQuery,
  onClear=S.SetQuery,onSubmit=function()
   local panel=f.searchResults
   local result=panel and panel.items and panel.items[panel.selected]
   if result then activate(result.group,result.entry)end
  end})
 local hide=f:GetScript('OnHide')
 f:SetScript('OnHide',function(self,...)
  back=nil
  if f.searchBack then f.searchBack:Hide()end
  edit:SetText('');S.SetQuery('')
  clearPendingInspector()
  if hide then hide(self,...)end
 end)
end
local tab=E.OnConfigTabSelected
E.OnConfigTabSelected=function(index,page)
 if tab then tab(index,page)end
 if pendingInspectorPage and pendingInspectorPage~=page then clearPendingInspector()end
 local f=E.configWindow
 if f.searchGlow then f.searchGlow:Hide();f.searchGlow=nil end
 if f.search then
  if S.query~=''then f.search:SetText('');S.SetQuery('')end
  f.search:ClearFocus()
 end
end
local open=E.OpenConfig
E.OpenConfig=function(...)local a,b=open(...);attach();return a,b end
function S.Open(query)
 E.OpenConfig()
 local edit=E.configWindow and E.configWindow.search
 if not edit then return end
 edit:SetText(query or '')
 edit:SetFocus()
 edit:HighlightText()
end
end

;(function()
-- Version 1 shares only the leaves declared below. Keep wire IDs and ranges
-- stable. New fields, types or semantics require a new format version.
do
local E=EpochModsStormscion
local P=E.Profiles
local S={}
E.LayoutSharing=S

local prefix='SUIL1:'
local maxCode=65536
local groups,groupByID,fields,fieldByID={},{},{},{}
local group
local function section(id,label)
 group={id=id,label=label,fields={}}
 groups[#groups+1]=group
 groupByID[id]=group
end
local function path(id)
 local keys={}
 for key in id:gmatch('[^.]+')do keys[#keys+1]=key end
 return keys
end
local function field(id,kind,minimum,maximum,optional)
 assert(not fieldByID[id],id)
 local entry={id=id,group=group,path=path(id),kind=kind,min=minimum,max=maximum,optional=optional}
 group.fields[#group.fields+1]=entry
 fields[#fields+1]=entry
 fieldByID[id]=entry
 return entry
end
local function add(base,kind,names,minimum,maximum,optional)
 for name in names:gmatch('%S+')do field(base..'.'..name,kind,minimum,maximum,optional)end
end
local function flags(base,names,optional)add(base,'bool',names,nil,nil,optional)end
local function numbers(base,names,minimum,maximum,optional)add(base,'number',names,minimum,maximum,optional)end
local function integers(base,names,minimum,maximum,optional)add(base,'integer',names,minimum,maximum,optional)end
local function colors(base,names,kind)add(base,kind or 'rgb',names)end
local function choices(base,names,values,optional)
 local allowed={}
 for value in values:gmatch('%S+')do allowed[value]=true end
 add(base,'choice',names,allowed,nil,optional)
end
local anchorPoints='TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT'
local function position(base,x,y,units,optional)
 local value=field(base..'.'..(x or 'x'),'position',units,nil,optional)
 value.second=path(base..'.'..(y or 'y'))
end

section('playerframe','Unit Frames')
flags('playerframe','enabled playerSmoothBars playerCombatGlow expandedHealth targetRange')
flags('playerframe','playerLowHealthPulse playerFadeOutOfCombat targetFadeOutOfCombat targetRangeHideUnknown')
flags('playerframe','portraitEffects playerClassPortrait targetClassPortrait playerEliteDragon priestPortrait priestPortraitTimer')
flags('playerframe','priestPlayerValues priestTargetValues priestAbsorbPlayer priestAbsorbTarget priestAbsorbTargetTarget priestAbsorbFocus priestAbsorbSchoolColor priestRangeTint priestManaTint')
integers('playerframe','animatedPortraits',1,4)
integers('playerframe','playerEliteDragonStyle',1,2)
integers('playerframe','unitBarTexture',1,5)
numbers('playerframe','unitFadeOpacity',0,100)
numbers('playerframe','priestAbsorbOpacity priestRangeStrength',0,100)
numbers('playerframe','priestRangeSize',1,100)
numbers('playerframe','priestValueFontSize',6,24)
numbers('playerframe','priestPlayerValueX priestTargetValueX',-100,100)
numbers('playerframe','priestPlayerValueY priestTargetValueY',-50,50)
numbers('playerframe','priestPortraitSize',8,32)
numbers('playerframe','priestPortraitX priestPortraitY',-30,30)
numbers('playerframe','targetRangeSize',20,44)
numbers('playerframe','targetRangeX',-100,100)
numbers('playerframe','targetRangeY',-50,50)
colors('playerframe','targetRangeColor priestAbsorbColor','named')
flags('playerframe.nativeAppearance','enabled player target hideHits')
flags('playerframe.nativeHealPrediction','enabled player target targettarget focus direct hots sharedStyle matchResources')
numbers('playerframe.nativeHealPrediction','opacity',0,100)
colors('playerframe.nativeHealPrediction','directColor hotColor')
local function native(name,attached)
 -- Arrange checks live anchor dependencies and protected visibility. These
 -- codes carry static geometry and leave attachment/visibilityRule local.
 local base='interface.nativeLayout.'..name
 position(base,nil,nil,'center',true)
 if attached then
  position(base,'parentOffsetX','parentOffsetY','local',true)
  position(base,'targetOffsetX','targetOffsetY','local',true)
 end
 numbers(base,'scale',.25,2,true)
 numbers(base,'alpha',0,1,true)
 numbers(base,'width height',1,2048,true)
 flags(base,'hidden',true)
end
for name in ('PlayerFrame TargetFrame FocusFrame CastingBarFrame WatchFrame ChatFrame1 WorldMapFrame DurabilityFrame UIErrorsFrame BankFrame QuestTimerFrame VehicleSeatIndicator VehicleMenuBar VehicleMenuBarLeaveButton'):gmatch('%S+')do native(name)end
for name in ('TargetFrameToT FocusFrameToT PetFrame TotemFrame RuneFrame PlayerFrameAlternateManaBar'):gmatch('%S+')do native(name,true)end
local legacyComboPath=path('interface.nativeLayout.ComboFrame')
local firstLegacyCombo=#fields+1
native('ComboFrame',true)
for i=firstLegacyCombo,#fields do fields[i].legacyCombo=true end
local comboField=field('interface.nativeLayout.TargetFrame.comboPoints','targetCombo',nil,nil,true)
for i=1,4 do
 native('PartyMemberFrame'..i)
 native('PartyMemberFrame'..i..'PetFrame',true)
 native('GroupLootFrame'..i)
 if i<=3 then native('MirrorTimer'..i)end
end

section('groupFrames','Party & Raid')
flags('groupFrames','enabled showHeals showShields fadeOutOfRange showHots showDefensives showDispels colorDebuffIcons showMissing showPreparation showRoles showLeader showLootMaster showThreat threatBar fitNames')
integers('groupFrames','role',1,5)
integers('groupFrames','textOutline power',1,3)
integers('groupFrames','nameLimit',0,24)
numbers('groupFrames','rangeOpacity',5,100)
for _,groupName in ipairs({'party','raid'})do
 local base='groupFrames.'..groupName
 position(base,nil,nil,'edge')
 flags(base,'native showSelf hidePortrait horizontal')
 numbers(base,'width',36,320)
 numbers(base,'height',12,100)
 numbers(base,'gap',0,40)
 numbers(base,'scale',40,200)
 integers(base,'barTexture',1,6)
 integers(base,'nameVisibility healthText',1,3)
 numbers(base,'nameSize healthSize',6,14)
 colors(base,'nameColor healthColor')
end
flags('groupFrames.party','pets tooltipsAtFrame')
numbers('groupFrames.party','powerHeight',0,20)
flags('groupFrames.raid','groupsVertical tanks keepTanks')
numbers('groupFrames.raid','groupGap',0,40)
integers('groupFrames.raid','layoutMode',1,3)
flags('groupFrames.raid.tile','horizontal groupsVertical showSelf')
numbers('groupFrames.raid.tile','width height',36,76)
numbers('groupFrames.raid.tile','gap groupGap',0,40)
integers('groupFrames.raid.tile','nameAnchor healthAnchor',1,3)
integers('groupFrames.raid.tile','hotAnchor defensiveAnchor debuffAnchor prepAnchor badgeAnchor markAnchor',1,4)
integers('groupFrames.raid.tile','powerEdge hotEdge threatEdge',1,5)
position('groupFrames.tanks',nil,nil,'edge')
flags('groupFrames.tanks','horizontal')

section('nameplates','Nameplates')
flags('nameplates','enabled npAlwaysHealth npHoverHealth npFitCollision npOpaque npAggroGlow npCompactClassification npNameHoverFull npNameHoverColorEnabled npDots npDebuffs npBuffs npComboPoints npLowerAuraIcons npHoverIconGrow')
numbers('nameplates','npScalePercent',20,150)
numbers('nameplates','npNameSizePercent',25,100)
numbers('nameplates','npXOffset npYOffset npBuffXOffset npBuffYOffset',-200,200)
numbers('nameplates','npIconSize',8,60)
numbers('nameplates','npHoverIconGrowth',0,100)
integers('nameplates','npDebuffAnchor npBuffAnchor',1,4)
integers('nameplates','npMaxIcons',1,20)
integers('nameplates','npTankThreat',1,3)
field('nameplates.npNameHoverColor','hex')

section('auras','Player Auras & Spell Tracking')
flags('auras','enabled thickTextOutline showCPABuffs showCPADebuffs showWeaponEnchants hideBlizzardBuffs hideBlizzardDebuffs hideBlizzardWeaponEnchants hideBuffStacks hideDebuffStacks priestDebuffBackground flashBuffs flashDebuffs hideBuffSwipe hideDebuffSwipe')
integers('auras','countdownDisplay',1,5)
numbers('auras','debuffBackgroundOpacity',0,100)
numbers('auras','debuffPulseSeconds',.5,3)
for _,kind in ipairs({'buff','debuff'})do
 integers('auras',kind..'Limit',1,64)
 integers('auras',kind..'IconsPerRow',1,16)
 numbers('auras',kind..'IconSize',12,48)
 numbers('auras',kind..'Scale',.25,2)
 numbers('auras',kind..'StackSize '..kind..'TimerSize',6,24)
 integers('auras',kind..'Growth',1,4)
 integers('auras',kind..'Wrap',1,2)
 integers('auras',kind..'Align',1,3)
 numbers('auras',kind..'Gap '..kind..'RowGap',0,24)
end
colors('auras.debuffColors','magic disease curse poison other','named')
for _,row in ipairs({'Buffs','Debuffs'})do
 local base='auras.'..row
 position(base,nil,nil,'edge',true)
 choices(base,'point',anchorPoints,true)
 flags(base,'flowOrigin',true)
end
for _,kind in ipairs({'dots','buffs','cooldowns'})do
 local base='auras.combatTimers.'..kind
 position(base,nil,nil,'center')
 integers(base,'mode',1,4)
 integers(base,'limit',1,16)
 numbers(base,'width',110,420)
 numbers(base,'height',14,32)
 numbers(base,'size',22,64)
 numbers(base,'timelineWidth',200,640)
 numbers(base,'miniWidth',200,640)
 numbers(base,'miniSize',22,64)
 numbers(base,'scale',.5,2)
end
flags('auras.combatTimers','icons time timelineBackground minimalTimeline myBuffs')
flags('auras.combatTimers','timelineUpwards',true)
numbers('auras.combatTimers','pinStyle',1,5,true)
integers('auras.combatTimers','timelineAuras',1,3)
integers('auras.combatTimers','horizon',1,6)
integers('auras.combatTimers','names',1,3)
integers('auras.combatTimers','texture',1,5)
for _,kind in ipairs({'missing','procs','cooldowns','priorityDebuffs','triggers'})do
 local base='auras.trackers.'..kind
 position(base,nil,nil,'center')
 flags(base,'enabled hidden showDuration')
 numbers(base,'opacity',0,100)
 numbers(base,'size',12,72)
 numbers(base,'gap',0,30)
 numbers(base,'scale',.25,2)
 integers(base,'limit perLine',1,32)
 integers(base,'align growth',1,4)
end

section('resources','Resources & Cast Bars')
flags('resources','enabled continuousMeters parallelHorizontal parallelSwapped segmentAnimation segmentTint statusIcons statusIconSquares healPrediction healPredictionSharedStyle castSpark')
flags('resources','layoutHidden',true)
position('resources','parallelX','parallelY','center')
integers('resources','parallelDirection',1,2)
integers('resources','segmentCount',10,32)
numbers('resources','parallelCurvature',0,4)
numbers('resources','parallelScale',.4,2.5)
numbers('resources','parallelDistance',4,600)
numbers('resources','parallelSpacing',4,24)
numbers('resources','segmentGapPixels',0,20)
numbers('resources','healPredictionOpacity',0,100)
for _,kind in ipairs({'health','mana','shield'})do
 local base='resources.'..kind
 flags(base,'enabled reverse oocFade')
 numbers(base,'width',8,60)
 numbers(base,'height',3,24)
 numbers(base,'textX textY',-300,300)
 numbers(base,'opacity oocOpacity',0,100)
 colors(base,'background textColor','rgba')
 if kind~='shield'then
  flags(base,'textEnabled textInherit lowHealthOpacity')
  integers(base,'style outline',1,3)
  integers(base,'textMode visibility',1,4)
  numbers(base,'fontSize',6,48)
  numbers(base,'textScale',25,250)
  colors(base,'color lowColor','rgba')
 end
end
flags('resources.shield','stackedReadout outside hideText flashExpiringShield')
integers('resources.shield','displayMode attach',1,2)
numbers('resources.shield','gap shellThickness',0,100)
numbers('resources.shield','textFontSize',6,48)
choices('resources.shield','segmentStyle','rounded chevron curved')
choices('resources.shield','textOutline','none outline thick')
colors('resources.shield','meterColor','rgba')
flags('resources.lanes','enabled emptyBackdrop compact timingGuides separateChannelColor comboNative comboCompact durationIcons')
numbers('resources.lanes','width swingWidth',1,20)
numbers('resources.lanes','castWidth',3,20)
numbers('resources.lanes','gap',2,20)
numbers('resources.lanes','comboSize',6,32)
numbers('resources.lanes','comboSpacing',0,20)
integers('resources.lanes','comboStyle',1,3)
numbers('resources.lanes','opacity backdropOpacity',0,100)
colors('resources.lanes','backdropColor hotColor castColor channelColor swingColor powerColor debuffColor fiveSecondColor comboColor comboEmptyColor')
for _,kind in ipairs({'otherOutside','otherInside','anchorFree','shared','shieldFree'})do
 flags('resources.lanes',kind..'Custom '..kind..'OocFade')
 numbers('resources.lanes',kind..'OocOpacity',0,100)
 colors('resources.lanes',kind..'Color')
end
numbers('resources.horizontalTimers','castWidth swingWidth',0,460,true)
numbers('resources.horizontalTimers','castHeight swingHeight',0,38,true)
numbers('resources.horizontalTimers','castStyle',1,2,true)
integers('resources.horizontalTimers','swingStyle',1,2,true)
flags('resources.horizontalTimers','showSpellRank showCastIcon showCastSpark showLagSpark contextCastColors',true)
flags('resources.horizontalTimers','resourceStyleOverride',true)
integers('resources.horizontalTimers','timerPrecision timerOutline',1,3,true)
integers('resources.horizontalTimers','timerFontSize',7,24,true)
numbers('resources.horizontalTimers','sparkIntensity',10,100,true)
for _,kind in ipairs({'cast','playerSwing','targetSwing'})do
 local base='resources.horizontalTimers.layouts.'..kind
 position(base,nil,nil,'center',true)
 numbers(base,'scale',.5,2,true)
 numbers(base,'width',70,460,true)
 numbers(base,'height',8,38,true)
 flags(base,'hidden borderless',true)
end

section('actionBars','Action Bars')
flags('actionBars','enabled')
flags('interface.actionLayout','enabled snap hideArt hideStacks showEmpty showPager')
numbers('interface.actionLayout','gap',0,18)
flags('interface.actionLabels','hotkeys macros')
for _,spec in ipairs({{'main',12},{'bottomLeft',12},{'bottomRight',12},{'right',12},{'right2',12},{'pet',10},{'stance',10},
 {'possess',2,true},{'vehicle',nil,true},{'menu',10},{'bags',6},{'paging',3},{'xp'},{'reputation'},
 {'page2',12},{'page3',12},{'page4',12},{'page5',12},{'page6',12}})do
 local base='interface.actionLayout.'..spec[1]
 field('interface.actionBarOutsideCombatOpacity.'..spec[1],'number',0,100).version=3
 field('interface.actionBarFadeHover.'..spec[1],'bool').version=3
 position(base..'.position',nil,nil,'center',true)
 flags(base,'custom backdrop',true)
 if not spec[3]then flags(base,'hidden',true)end
 numbers(base,'scale',45,160,true)
 numbers(base,'opacity',20,100,true)
 if spec[2]then
  integers(base,'direction',1,4,true)
  integers(base,'columns',1,spec[2],true)
  if not spec[3]then integers(base,'count',1,spec[2],true)end
 end
 if spec[2]==12 then integers(base,'emptySlots',1,3,true)end
end
flags('interface.actionLayout.menu','compact',true)
numbers('interface.actionLayout.menu','gap',0,18,true)
numbers('interface.actionLayout.bags','gap',0,18,true)
section('experience','Experience & Reputation')
integers('interface.experience','mode',1,3)
choices('interface.experience','anchor','actionBars screen',true)
flags('interface.experience','hidden levelCircle hideReputation',true)
position('interface.experience.position',nil,nil,'center',true)
position('interface.experience.readoutPosition',nil,nil,'local',true)
colors('interface.experience','color restedColor reputationColor')
numbers('interface.experience','width',70,2048,true)
numbers('interface.experience','height',3,24,true)
numbers('interface.experience','scale',50,160,true)
numbers('interface.experience','opacity',25,100,true)

section('minimapControls','Minimap & World Map')
flags('minimapControls','enabled')
flags('interface.minimapLayout','enabled hidden')
flags('interface.minimapButtons','zoom calendar map')
flags('interface','worldMapCoords worldMapDrag')
numbers('interface.minimapLayout','scale',1,4)
numbers('interface.minimapLayout','cluster',1,2)
position('interface.minimapLayout',nil,nil,'edge')
choices('interface.minimapLayout','point relative',anchorPoints)
native('MinimapCluster');native('MinimapZoneTextButton')
integers('interface.groupMapPins','mode',1,3)
numbers('interface.groupMapPins','scale',50,200)
section('questing','Questing')
flags('questing','enabled worldMap minimap nameplateIcons mapScaleOverride completionNotice')
integers('questing','mapClustering',1,5)
integers('questing','zoneClustering miniClustering',1,3)
numbers('questing','iconScale worldPinScale miniPinScale',60,160)
numbers('questing','dungeonPanelOpacity',0,100)
position('questing.completionBannerLayout',nil,nil,'edge',true)
numbers('questing.completionBannerLayout','width',120,640,true)
numbers('questing.completionBannerLayout','height',44,120,true)
numbers('questing.completionBannerLayout','scale',50,175,true)

section('bags','Bags')
flags('bags','equipmentQualityBorders excludeBagBarQualityBorders')
numbers('bags','backgroundOpacity',0,100)
flags('bags.unified','enabled categories splitMaterials alignedRows showKeys')
integers('bags.unified','columns',3,18)
numbers('bags.unified','scale',50,150)
position('bags.unified.position',nil,nil,'edge',true)
native('StormUIBackpackAnchor')
section('itemrack','Gear Rack Displays')
flags('itemrack','trinkets vertical showText fadeNearReady fadeOutOfCombat readyGlow')
field('itemrack.trinketOocOpacity','number',0,100).version=3
position('itemrack',nil,nil,'center')
numbers('itemrack','size',16,96)
numbers('itemrack','spacing swapSpacing',0,32)
numbers('itemrack','scale',.5,2)
numbers('itemrack','readySeconds',0,60)

section('displays','HUD Displays')
flags('displays.loot','enabled items rolls money professions skills quests')
position('displays.loot',nil,nil,'center')
position('displays.loot','rollX','rollY','center',true)
numbers('displays.loot','rollScale',50,150,true)
flags('displays.loot','rollPlaced',true)
numbers('displays.loot','scale',50,175)
numbers('displays.loot','backdrop',0,85)
flags('displays.banners','reputation flightPaths')
flags('displays.combat','enabled incoming outgoing outcomes icons extras ready')
numbers('displays.combat','scale',50,175)
for _,side in ipairs({'incoming','outgoing','ready'})do position('displays.combat',side..'X',side..'Y','center')end
section('alerts','Alerts')
flags('alerts','ccEnabled')
flags('alerts.loc','showBackground showRedLines enableAnimations enablePulse showStatusText dynamicTextOn timerDecimal')
flags('alerts.loc','layoutHidden',true)
numbers('alerts.loc','frameScale',.25,2)
position('alerts.loc','frameX','frameY','edge')
choices('alerts.loc','framePoint frameRelative',anchorPoints)
section('nearby','Nearby List')
flags('nearby','showList')
position('nearby',nil,nil,'center',true)
numbers('nearby','scale',50,150,true)

section('combatText','Combat Text')
flags('combatText','enabled icons names spellNames schoolColors classColors partialEffects overheal overkill shortAmounts')
numbers('combatText','normalSize',8,40)
numbers('combatText','criticalSize',8,60)
numbers('combatText','opacity',10,100)
numbers('combatText','iconScale',25,250)
integers('combatText','outline',1,3)
for _,kind in ipairs({'incoming','outgoing','notices','ready'})do
 local base='combatText.areas.'..kind
 position(base,nil,nil,'center')
 numbers(base,'width',65,650)
 numbers(base,'height',12,500)
 numbers(base,'scale',35,200)
 numbers(base,'opacity normalOpacity criticalOpacity',0,100)
 numbers(base,'backdrop',0,85)
 numbers(base,'iconScale',0,250)
 numbers(base,'duration stickyDuration',.25,8)
 numbers(base,'fade stickyFade',0,.98)
 numbers(base,'spacing',0,40)
 numbers(base,'normalSize',0,60)
 numbers(base,'criticalSize',0,75)
 integers(base,'capacity',1,32)
 integers(base,'outline normalOutline criticalOutline',0,3)
 flags(base,'overrideAppearance hidden icons iconOnly damageIcons healingIcons otherIcons')
 choices(base,'style','Straight Parabola Angled Horizontal Static Three_Lanes Three_Lane_Crit QuickFade')
 choices(base,'stickyStyle','Pow Static Three_Lane_Crit QuickFade')
 choices(base,'behavior','Normal CurvedLeft CurvedRight AngleUp AngleDown GrowUp GrowDown Jiggle')
 choices(base,'direction stickyDirection','Up Down Left Right Alternate')
 choices(base,'stickyBehavior','Normal CurvedLeft CurvedRight AngleUp AngleDown GrowUp GrowDown Jiggle')
 choices(base,'alignment stickyAlignment','Left Center Right')
 choices(base,'iconSide','Left Right')
end

section('combatMeter','Combat Meter')
flags('combatMeter','enabled hidden collapsed classColors barBorders showShare headerOnHover showBackground')
position('combatMeter',nil,nil,'center')
colors('combatMeter','barColor barBorderColor')
integers('combatMeter','barTexture',1,6)
integers('combatMeter','font iconMode',1,4)
integers('combatMeter','numberFormat',1,2)
integers('combatMeter','readout outline',1,3)
numbers('combatMeter','textSize',8,20)
numbers('combatMeter','barBorderSize',0,4)
numbers('combatMeter','scale',40,160)
numbers('combatMeter','width',210,560)
numbers('combatMeter','rowHeight',15,34)
numbers('combatMeter','rowGap',0,12)
integers('combatMeter','rows',3,16)
numbers('combatMeter','background idleOpacity combatOpacity',0,100)

section('cooldowns','Cooldowns')
flags('cooldowns','enabled text fit decimals swipe actionReadyFlash flash colorByExpiry')
integers('cooldowns','format',1,4)
numbers('cooldowns','textSize',6,48)
numbers('cooldowns','swipeOpacity',0,100)
numbers('cooldowns','warning',1,100)
colors('cooldowns','soonColor shortColor longColor')
for _,kind in ipairs({'actions','equipment','trinkets','rings','nativeAuras','playerBuffs','playerDebuffs','nameplates','groupBuffs','groupFrames'})do
 local base='cooldowns.surfaces.'..kind
 integers(base,'swipe flash',1,3,true)
 integers(base,'text',1,kind=='nameplates'and 4 or 3,true)
 flags(base,'customOpacity',true)
 numbers(base,'opacity',0,100,true)
end
section('chat','Chat')
flags('chat.colors','classNames raid')
flags('chat.layout','buttons unclamp resize')
section('tooltips','Tooltips')
flags('tooltips','enabled')
flags('interface.tooltipStyle','enabled hideHealth')
numbers('interface.tooltipStyle','scale',.5,2)
flags('interface.tooltipAnchor','follow')
integers('interface.tooltipAnchor','mode corner',1,4)
numbers('interface.tooltipAnchor','followX followY cursorX cursorY',-128,128)
position('interface.tooltipAnchor',nil,nil,'edge')
section('interface','Interface Styling')
flags('interface.errorLayout','enabled compact quickFade')
flags('interface','hideGryphons stockAuraSwipes')
numbers('interface','actionBarsFadeOpacity',0,100)
section('healing','Healing Appearance')
colors('healing','directColor hotColor')
numbers('healing','opacity',0,100)
section('rings','Radial Rings Appearance')
numbers('rings','scale',45,135)
flags('rings','animate')
section('stormbar','StormBar')
field('stormbar.bars','stormbars',nil,nil,true)

local function finite(value)
 return type(value)=='number'and value==value and math.abs(value)<math.huge
end
local function numberText(value)
 if value==0 then return '0'end
 return (('%.10f'):format(value):gsub('0+$',''):gsub('%.$',''))
end
local function bounded(value,low,high,integer)
 return finite(value)and value>=low and value<=high and (not integer or value%1==0)
end
local function parseNumber(token)
 if #token<=24 and token:match('^%-?%d+%.?%d*$')then return tonumber(token)end
end
local function read(data,keys)
 for _,key in ipairs(keys)do
  if type(data)~='table'then return end
  data=data[key]
 end
 return data
end
local function screen()
 local width,height=UIParent:GetWidth(),UIParent:GetHeight()
 if bounded(width,1,16384)and bounded(height,1,16384)then return width,height end
end
local function positionBounds(units,width,height)
 if units=='local'then return 1,1,2048 end
 return width,height,units=='center'and .5 or 1
end
local function encode(entry,value,second,width,height)
 local kind=entry.kind
 if kind=='stormbars'then
  if value and E.StormBar then return E.StormBar.ExportBars(value)end
  return
 end
 if value==nil and second==nil and entry.optional then return '~'end
 if kind=='targetCombo'then
  local combo=E.NativeLayout.NormalizeComboPoints(value)
  if not combo then return '~'end
  return table.concat({combo.anchor,numberText(combo.x),numberText(combo.y),combo.hidden and '1'or '0'},',')
 end
 if kind=='position'then
  local sx,sy,limit=positionBounds(entry.min,width,height)
  if not (finite(value)and finite(second))then return end
  -- Clamp legacy off-screen anchors to the edge of the destination view.
  local x=math.max(-limit,math.min(limit,value/sx))
  local y=math.max(-limit,math.min(limit,second/sy))
  return numberText(x)..','..numberText(y)
 end
 if kind=='bool'then
  if type(value)=='boolean'then return value and '1'or '0'end
 elseif kind=='number'or kind=='integer'then
  if bounded(value,entry.min,entry.max,kind=='integer')then return numberText(value)end
 elseif kind=='choice'and type(value)=='string'then
  local token=value:gsub(' ','_')
  if entry.min[token]then return token end
 elseif kind=='hex'and type(value)=='string'and #value==6 and value:match('^%x+$')then
  return value:upper()
 elseif (kind=='rgb'or kind=='rgba'or kind=='named')and type(value)=='table'then
  local values={value.r or value[1],value.g or value[2],value.b or value[3]}
  local count=kind=='rgba'and 4 or 3
  if count==4 then values[4]=value.a or value[4]or 1 end
  for i=1,count do
   if not bounded(values[i],0,1)then return end
   values[i]=numberText(values[i])
  end
  return table.concat(values,',')
 end
end
local function decode(entry,token,width,height)
 if entry.kind=='stormbars'then
  local bars=E.StormBar and E.StormBar.ImportBars(token)
  return not not bars,bars
 end
 if token=='~'and entry.optional then return true end
 local kind=entry.kind
 if kind=='targetCombo'then
  local anchor,a,b,hidden=token:match('^(%l+),([^,]+),([^,]+),([01])$')
  if not anchor then return false end
  local N=E.NativeLayout
  local x,y=parseNumber(a),parseNumber(b)
  local limit=anchor=='legacy'and N.LegacyComboOffsetLimit or N.ComboOffsetLimit
  if not (bounded(x,-limit,limit)and bounded(y,-limit,limit))then return false end
  for _,choice in ipairs(N.ComboAnchorChoices(anchor))do
   if choice.value==anchor then return true,N.NormalizeComboPoints({anchor=anchor,x=x,y=y,hidden=hidden=='1'})end
  end
  return false
 end
 if kind=='position'then
  local a,b=token:match('^([^,]+),([^,]+)$')
  if not a then return false end
  local x,y=parseNumber(a),parseNumber(b)
  local sx,sy,limit=positionBounds(entry.min,width,height)
  if bounded(x,-limit,limit)and bounded(y,-limit,limit)then return true,x*sx,y*sy end
 elseif kind=='bool'then
  if token=='0'or token=='1'then return true,token=='1'end
 elseif kind=='number'or kind=='integer'then
  local value=parseNumber(token)
  if bounded(value,entry.min,entry.max,kind=='integer')then return true,value end
 elseif kind=='choice'then
  if entry.min[token]then return true,(token:gsub('_',' '))end
 elseif kind=='hex'then
  if #token==6 and token:match('^%x+$')then return true,token:upper()end
 else
  local a,b,c,d=token:match('^([^,]+),([^,]+),([^,]+),([^,]+)$')
  if kind~='rgba'then a,b,c=token:match('^([^,]+),([^,]+),([^,]+)$')end
  if not a then return false end
  local r,g,bv=parseNumber(a),parseNumber(b),parseNumber(c)
  if not (bounded(r,0,1)and bounded(g,0,1)and bounded(bv,0,1))then return false end
  if kind=='named'then return true,{r=r,g=g,b=bv}end
  if kind=='rgb'then return true,{r,g,bv}end
  local alpha=parseNumber(d)
  if bounded(alpha,0,1)then return true,{r,g,bv,alpha}end
 end
 return false
end

local function selected(scope)
 return scope=='all'and fields or groupByID[scope]and groupByID[scope].fields
end
local function environment()
 local context,profile=P.LayoutContext()
 if not context then return nil,'Waiting for character settings.'end
 local width,height=screen()
 if not width then return nil,'The screen size is unavailable.'end
 return {context=context,profile=profile,width=width,height=height}
end
local function copy(value)
 if type(value)~='table'then return value end
 local result={}
 for key,child in pairs(value)do result[key]=copy(child)end
 return result
end
local function equal(a,b)
 if a==b then return true end
 if type(a)~='table'or type(b)~='table'then return false end
 for key,value in pairs(a)do if not equal(value,b[key])then return false end end
 for key in pairs(b)do if a[key]==nil then return false end end
 return true
end
local function valueForExport(env,entry,keys)
 local value=read(env.profile,keys)
 if value~=nil or entry.optional then return value end
 local owner=keys[1]
 local C=E.CPA
 local baseline=env.defaults[owner]
 if baseline==nil then
  baseline=(E.ProfileDefaults and E.ProfileDefaults(env.profile,owner)or E.DefaultProfile(owner))or {}
  env.defaults[owner]=baseline
 end
 local default=read({[owner]=baseline},keys)
 if default~=nil then return default end
 local fallback=read({[owner]=C and C.defaults and C.defaults[owner]},keys)
 if fallback~=nil then return fallback end
 return read(P.defaults,keys)
end
local function isBuiltinArea(entry)
 return entry.path[1]=='combatText'and entry.path[2]=='areas'
end
local areaPath={'combatText','areas'}
local areaOrderPath={'combatText','order'}
-- Match the initial shape supplied by Combat Text when its load-on-demand
-- runtime first runs. The initial order is also the runtime's default.
local initialAreas={
 incoming={name='Incoming',x=-180,y=15,style='Parabola',behavior='CurvedLeft',iconSide='Left',alignment='Right'},
 outgoing={name='Outgoing',x=180,y=15,style='Parabola',behavior='CurvedRight',iconSide='Right',alignment='Left'},
 notices={name='Notifications',x=0,y=140,style='Straight'},
 ready={name='Static / Ready',x=0,y=-140,style='Static',iconScale=150},
}
local function builtinPresent(profile,entry)
 return not isBuiltinArea(entry)or type(read(profile,{'combatText','areas',entry.path[3]}))=='table'
end
-- Older clients reject unfamiliar keys. Keep older codes whenever their
-- original ranges can express all settings in this export.
local function requiredVersion(entry,value)
 if entry.kind=='stormbars'or entry==comboField then return 2 end
 if entry.id=='playerframe.unitFadeOpacity'and value and value<10 then return 3 end
 return entry.version or 1
end
function S.Export(scope)
 scope=scope or 'all'
 local entries=selected(scope)
 if not entries then return nil,'Unknown layout module.'end
 local env,message=environment()
 if not env then return nil,message end
 env.defaults={}
 local parts={prefix..scope}
 local version=1
 for _,entry in ipairs(entries)do
  if not entry.legacyCombo and (entry~=comboField or E.NativeLayout)and builtinPresent(env.profile,entry)then
   local value=valueForExport(env,entry,entry.path)
   if entry==comboField then value=E.NativeLayout.TargetComboPoints(read(env.profile,{'interface','nativeLayout'}))end
   local second=entry.second and valueForExport(env,entry,entry.second)
   local token=encode(entry,value,second,env.width,env.height)
   if token then
    version=math.max(version,requiredVersion(entry,value))
    parts[#parts+1]=entry.id..'='..token
   end
  end
 end
 if #parts==1 then return nil,'This module has no shareable settings yet.'end
 parts[1]='SUIL'..version..':'..scope
 local code=table.concat(parts,';')
 if #code>maxCode then return nil,'This layout code is too long.'end
 return code
end

local function parse(code,width,height)
 if type(code)~='string'or #code>maxCode then return nil,'Invalid layout code or code is too long.'end
 local first=code:find('%S')
 if not first then return nil,'Paste a Storm UI layout code.'end
 local last=#code-code:reverse():find('%S')+1
 code=code:sub(first,last)
 if code:sub(1,5)=='SUI1:'then
  local T=E.PlayerAuras and E.PlayerAuras.CombatTimers
  local timerData=T and T.ParseLayout(code)
  if not timerData then return nil,'Invalid timer layout code.'end
  local entries={}
  for _,entry in ipairs(groupByID.auras.fields)do
   local values=entry.path[2]=='combatTimers'and timerData[entry.path[3]]
   if values then
    entries[#entries+1]={field=entry,value=values[entry.path[4]],second=entry.second and values[entry.second[4]]}
   end
  end
  return entries,'timers'
 end
 local version,scope,body=code:match('^SUIL([123]):([%a]+);(.+)$')
 version=tonumber(version)
 if not scope or not selected(scope)or body:sub(1,1)==';'or body:sub(-1)==';'or body:find(';;',1,true)then
  return nil,'Malformed layout code.'
 end
 local entries,seen={},{}
 local required=1
 local legacyCombo,hasLegacyCombo={},false
 for part in body:gmatch('[^;]+')do
  local id,token=part:match('^([%w.]+)=([^=]+)$')
  local entry=fieldByID[id]
  if entry==comboField and not E.NativeLayout then return nil,'Target combo points are unavailable.'end
  if not entry or seen[entry]or (scope~='all'and entry.group.id~=scope)then
   return nil,'The code contains an unknown, duplicate or out-of-scope setting.'
  end
  local valid,value,second=decode(entry,token,width,height)
  if not valid then return nil,'Invalid value for '..entry.id..'.'end
  required=math.max(required,requiredVersion(entry,value))
  seen[entry]=true
  if entry.legacyCombo then
   local key=entry.path[4]
   if key=='parentOffsetX'or key=='targetOffsetX'or key=='hidden'then
    legacyCombo[key]=value;hasLegacyCombo=true
    if entry.second then legacyCombo[entry.second[4]]=second end
   end
  else entries[#entries+1]={field=entry,value=value,second=second}end
 end
 if seen[comboField]and hasLegacyCombo then return nil,'The code contains two target combo point layouts.'end
 if version~=required then return nil,'The layout version does not match its settings.'end
 if hasLegacyCombo and E.NativeLayout then
  entries[#entries+1]={field=comboField,value=E.NativeLayout.NormalizeComboPoints(nil,legacyCombo)}
 end
 return entries,scope
end

local plans=setmetatable({},{__mode='k'})
local undo
local function describe(entry,value,second,width,height)
 if value==nil and second==nil then return 'Default'end
 if entry.kind=='stormbars'then return #value..' configured bars'end
 if entry==comboField then
  local combo=E.NativeLayout.NormalizeComboPoints(value)
  if not combo then return 'Default'end
  for _,choice in ipairs(E.NativeLayout.ComboAnchorChoices(combo.anchor))do
   if choice.value==combo.anchor then
    return ('%s (%g, %g)%s'):format(choice.label,combo.x,combo.y,combo.hidden and ' · Hidden'or '')
   end
  end
 end
 if entry.kind=='bool'and type(value)=='boolean'then return value and 'On'or 'Off'end
 local token=encode(entry,value,second,width,height)
 if not token then return 'Local value'end
 if entry.kind=='position'then return ('(%.1f, %.1f)'):format(value,second)end
 if entry.kind=='choice'then return value end
 return token
end
local function hiddenWidgets(bars)
 local notes={}
 for _,bar in ipairs(bars)do
  local edge=bar.edge:sub(1,1)..bar.edge:sub(2):lower()
  for _,widget in ipairs(bar.rows[1])do
   if widget.hidden then
    local entry=E.StormBar.widgets[widget.id]
    local name=widget.label or ''
    if name==''then name=entry and entry.name or widget.id end
    notes[#notes+1]=('%s bar · Will be hidden · %s'):format(edge,name)
   end
  end
 end
 return notes
end
local function leaf(data,keys,value)
 return {path=keys,before=copy(read(data,keys)),value=value}
end
local function matches(before,value)
 if finite(before)and finite(value)then return math.abs(before-value)<.000001 end
 return equal(before,value)
end
function S.Preview(code)
 local env,message=environment()
 if not env then return nil,message end
 local entries,scope=parse(code,env.width,env.height)
 if not entries then return nil,scope end
 local result={scope=scope,groups={},count=0,skipped=0}
 local plan={context=env.context,width=env.width,height=env.height,watches={},changes={}}
 local byGroup={}
 local freshAreas=read(env.profile,areaPath)==nil and read(env.profile,areaOrderPath)==nil
 for _,incoming in ipairs(entries)do
  local entry=incoming.field
  local bootstrap=freshAreas and isBuiltinArea(entry)
  if bootstrap or builtinPresent(env.profile,entry)then
   local current=bootstrap and {combatText={areas=initialAreas}}or env.profile
   local a=leaf(current,entry.path,incoming.value)
   local b=entry.second and leaf(current,entry.second,incoming.second)
   local row=b and {a,b}or {a}
   local legacy=entry==comboField and leaf(current,legacyComboPath)
   if legacy then row[#row+1]=legacy end
   if not bootstrap then plan.watches[#plan.watches+1]=row end
   if not matches(a.before,a.value)or b and not matches(b.before,b.value)or legacy and legacy.before~=nil then
    local module=byGroup[entry.group]
    if not module then
     module={id=entry.group.id,label=entry.group.label,changes={}}
     byGroup[entry.group]=module
    end
    local previous=a.before
    if legacy then previous=E.NativeLayout.NormalizeComboPoints(a.before,legacy.before)end
    local before=describe(entry,previous,b and b.before,env.width,env.height)
    local after=describe(entry,a.value,b and b.value,env.width,env.height)
    local notes=entry.kind=='stormbars'and hiddenWidgets(a.value)
    module.changes[#module.changes+1]={id=entry.id,before=before,after=after,notes=notes or nil}
    row.bootstrap=bootstrap
    if bootstrap then plan.initializesAreas=true end
    plan.changes[#plan.changes+1]=row
    result.count=result.count+1
   end
  else result.skipped=result.skipped+1 end
 end
 for _,module in ipairs(groups)do
  if byGroup[module]then result.groups[#result.groups+1]=byGroup[module]end
 end
 plans[result]=plan
 return result
end

local function flatten(rows)
 local edits={}
 for _,row in ipairs(rows)do for _,edit in ipairs(row)do edits[#edits+1]=edit end end
 return edits
end
local function stillMatches(profile,row,side)
 for _,edit in ipairs(row)do if not equal(read(profile,edit.path),edit[side])then return false end end
 return true
end
function S.Apply(preview)
 local plan=plans[preview]
 if not plan then return false,'Preview the layout code first.'end
 local env,message=environment()
 if not env then return false,message end
 local ok,reason=P.LayoutEditStatus(plan.context)
 if not ok then return false,reason end
 if env.width~=plan.width or env.height~=plan.height then return false,'Screen size changed. Preview the code again.'end
 for _,row in ipairs(plan.watches)do
  if not stillMatches(env.profile,row,'before')then return false,'Layout settings changed. Preview the code again.'end
 end
 local edits={}
 local newAreas
 if plan.initializesAreas then
  if read(env.profile,areaPath)~=nil or read(env.profile,areaOrderPath)~=nil then
   return false,'Scroll areas changed. Preview the code again.'
  end
  newAreas=copy(initialAreas)
  edits[1]={path=areaPath,value=newAreas}
 end
 for _,row in ipairs(plan.changes)do
  for _,edit in ipairs(row)do
   if row.bootstrap then newAreas[edit.path[3]][edit.path[4]]=edit.value
   else edits[#edits+1]=edit end
  end
 end
 ok,reason=P.ApplyLayoutEdits(plan.context,edits)
 if not ok then return false,reason end
 local rows={}
 for _,row in ipairs(plan.changes)do
  local restored={}
  for _,edit in ipairs(row)do restored[#restored+1]=leaf(env.profile,edit.path,edit.before)end
  if not stillMatches(env.profile,row,'before')then rows[#rows+1]=restored end
 end
 undo={context=plan.context,rows=rows}
 plans[preview]=nil
 return true,('%d layout settings applied.'):format(#plan.changes)
end
function S.CanUndo()
 return undo~=nil and #undo.rows>0 and undo.context==P.LayoutContext()
end
function S.Undo()
 if not S.CanUndo()then return false,'No layout import to undo for this profile.'end
 local ok,message=P.LayoutEditStatus(undo.context)
 if not ok then return false,message end
 local _,profile=P.LayoutContext()
 local rows,skipped={},0
 for _,row in ipairs(undo.rows)do
  if stillMatches(profile,row,'before')then rows[#rows+1]=row else skipped=skipped+1 end
 end
 if #rows>0 then
  ok,message=P.ApplyLayoutEdits(undo.context,flatten(rows))
  if not ok then return false,message end
 end
 undo=nil
 return true,('%d layout settings restored. %d later edits kept.'):format(#rows,skipped)
end

local window
local function buildWindow()
 local W,C=E.ConfigWidgets,E.CPA
 local f=CreateFrame('Frame','StormUILayoutSharing',UIParent)
 f:Hide()
 f:SetSize(704,472)
 f:SetPoint('CENTER',UIParent,'CENTER')
 f:SetFrameStrata('FULLSCREEN_DIALOG')
 f:SetClampedToScreen(true)
 f:EnableMouse(true)
 C.SetPanelAppearance(f,'window')
 W.text(f,'Share layouts',16,-14,15,644)
 local close=CreateFrame('Button',nil,f,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',-4,-4)
 close:SetScript('OnClick',function()f:Hide()end)
 local privacy=W.text(f,'Shares visual settings only. Bindings, automation, equipment sets, history, custom lists, frame attachments and visibility rules stay local.',16,-42,11,666)
 privacy:SetHeight(32)

 local scope='all'
 local options={{value='all',label='Full visual layout'}}
 for _,module in ipairs(groups)do options[#options+1]={value=module.id,label=module.label}end
 local choice=W.dropdown(f,options[1].label,270,function(self)
  E.ResourceChoiceMenu(self,options,scope,function(value,option)
   scope=value
   self:SetText(option and option.label or (groupByID[value]and groupByID[value].label or options[1].label))
  end)
 end)
 choice:SetPoint('TOPLEFT',f,'TOPLEFT',16,-80)
 W.text(f,'Copy with Ctrl+C, or paste a SUIL1, SUIL2 or SUI1 timer code.',16,-116,11,666)

 local codeScroll=CreateFrame('ScrollFrame','StormUILayoutCodeScroll',f,'UIPanelScrollFrameTemplate')
 codeScroll:SetSize(640,72)
 codeScroll:SetPoint('TOPLEFT',f,'TOPLEFT',16,-136)
 local edit=W.editBox(codeScroll,640,72)
 edit:SetAutoFocus(false)
 edit:SetMultiLine(true)
 -- Allow one extra character so a too-long paste cannot become valid by truncation.
 edit:SetMaxLetters(maxCode+1)
 codeScroll:SetScrollChild(edit)
 edit:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 edit:SetScript('OnCursorChanged',function(_,_,y,_,height)
  local top=codeScroll:GetVerticalScroll()
  if -y<top then codeScroll:SetVerticalScroll(-y)
  elseif -y+height>top+72 then codeScroll:SetVerticalScroll(-y+height-72)end
 end)

 local status=W.text(f,'',16,-218,11,666)
 status:SetHeight(30)
 local diff=CreateFrame('ScrollFrame','StormUILayoutDiffScroll',f,'UIPanelScrollFrameTemplate')
 local diffHeight,lineHeight=171,16
 diff:SetSize(640,diffHeight)
 diff:SetPoint('TOPLEFT',f,'TOPLEFT',16,-253)
 local content=CreateFrame('Frame',nil,diff)
 content:SetSize(640,diffHeight)
 diff:SetScrollChild(content)
 local lines,labels={},{}
 for i=1,math.ceil(diffHeight/lineHeight)+1 do
  local label=W.text(content,'',2,0,11,636)
  label:SetHeight(lineHeight)
  if label.SetWordWrap then label:SetWordWrap(false)end
  labels[i]=label
 end
 local function drawDetails()
  local first=math.floor(diff:GetVerticalScroll()/lineHeight)
  for index,label in ipairs(labels)do
   label:ClearAllPoints()
   label:SetPoint('TOPLEFT',content,'TOPLEFT',2,-(first+index-1)*lineHeight)
   label:SetText(lines[first+index]or '')
  end
 end
 diff:HookScript('OnVerticalScroll',drawDetails)
 local preview,apply,back
 local function showDetails(details)
  lines=details
  content:SetHeight(math.max(diffHeight,#lines*lineHeight))
  diff:SetVerticalScroll(0)
  diff:UpdateScrollChildRect()
  drawDetails()
 end
 local function clearPreview()
  preview=nil
  if apply then apply:Disable()end
  showDetails({})
 end
 local function refreshUndo()
  if S.CanUndo()then back:Enable()else back:Disable()end
 end
 local function export()
  local code,message=S.Export(scope)
  if not code then status:SetText(message);return end
  edit:SetText(code)
  edit:SetFocus()
  edit:HighlightText()
  status:SetText('Layout code selected. Press Ctrl+C to copy.')
 end
 local copyButton=W.button(f,'Generate code',124,export)
 copyButton:SetPoint('LEFT',choice,'RIGHT',8,0)
 local paste=W.button(f,'Paste code',106,function()
  edit:SetText('');edit:SetFocus();status:SetText('Press Ctrl+V to paste, then choose Preview changes.')
 end)
 paste:SetPoint('LEFT',copyButton,'RIGHT',8,0)
 edit:SetScript('OnTextChanged',function(self)
  clearPreview()
  status:SetText('')
  local code=self:GetText()
  local _,lineBreaks=code:gsub('\n','')
  self:SetHeight(math.max(72,(math.ceil(#code/76)+lineBreaks)*16+12))
  codeScroll:SetVerticalScroll(0)
  codeScroll:UpdateScrollChildRect()
 end)
 local check=W.button(f,'Preview changes',138,function()
  edit:ClearFocus()
  clearPreview()
  local result,message=S.Preview(edit:GetText())
  if not result then status:SetText(message);return end
  preview=result
  local name,shared=P.Info()
  local target=(name or 'Active profile'):gsub('|','||')
  local count=('%d changes in %s%s.'):format(result.count,target,shared and ' (shared profile)'or '')
  if result.skipped>0 then count=count..' Missing built-in scroll areas were skipped.'end
  status:SetText(count)
  local lines={}
  for _,module in ipairs(result.groups)do
   if #lines>0 then lines[#lines+1]=''end
   lines[#lines+1]='|cffffd174'..module.label..'|r'
   for _,change in ipairs(module.changes)do
    lines[#lines+1]=('%s   %s  →  %s'):format(change.id,change.before,change.after)
    for _,note in ipairs(change.notes or {})do lines[#lines+1]='  '..note end
   end
  end
  showDetails(lines)
  if result.count>0 then apply:Enable()end
 end)
 check:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',16,14)
 back=W.button(f,'Undo import',114,function()
  local ok,message=S.Undo()
  clearPreview();refreshUndo();status:SetText(message)
 end)
 back:SetPoint('LEFT',check,'RIGHT',8,0)
 apply=W.button(f,'Apply changes',128,function()
  local ok,message=S.Apply(preview)
  if ok then clearPreview()end
  refreshUndo();status:SetText(message)
 end)
 apply:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-16,14)
 f:SetScript('OnHide',function()
  edit:ClearFocus()
  if E.HideChoiceMenu then E.HideChoiceMenu()end
 end)
 f:SetScript('OnShow',function()
  f:SetScale(math.min(E.GetConfigScale(),UIParent:GetWidth()/724,UIParent:GetHeight()/492))
  clearPreview();refreshUndo()
  if edit:GetText()==''then status:SetText('Choose a module to generate a code, or paste a code to import.')
  else status:SetText('Preview the code to compare it with your current profile.')end
 end)
 C.RegisterEscapeWindow(f)
 return f
end
function E.OpenLayoutSharing()
 if not E.ConfigWidgets then E.Print('Layout sharing is still loading.');return end
 window=window or buildWindow()
 window:Show()
 return window
end
SLASH_STORMUILAYOUTSHARING1='/suilayout'
SlashCmdList.STORMUILAYOUTSHARING=E.OpenLayoutSharing
end

end)()