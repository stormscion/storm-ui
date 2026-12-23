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
