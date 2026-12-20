local E = EpochModsStormscion
local U = {}
E.UIControls = U

local white = [[Interface\Buttons\WHITE8X8]]
local fieldBackdrop = {bgFile=white, edgeFile=white, edgeSize=1.5}
local fieldBorder = {.40, .52, .60, 1}
local focusBorder = {.62, .86, 1, 1}
local errorColor = {1, .57, .46, 1}
local contrastFill = {.015, .02, .028, 1}
local contrastBorder = {.72, .82, .90, 1}
local contrastFocus = {1, .90, .54, 1}
local contrastError = {1, .69, .62, 1}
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

function U.ThemeColor(region, method, normal, contrast)
    local styles = colors[region]
    if not styles then styles = {}; colors[region] = styles end
    local style = styles[method]
    if not style then style = {}; styles[method] = style end
    style[1], style[2] = normal, contrast
    region[method](region, unpack(higherContrast() and contrast or normal))
end

function U.TextTone(region, tone, normal)
    local style = textTones[tone]
    U.ThemeColor(region, 'SetTextColor', normal or style[1], style[2])
end

function U.RefreshContrast()
    local index = higherContrast() and 2 or 1
    for region, styles in pairs(colors) do
        for method, style in pairs(styles) do region[method](region, unpack(style[index])) end
    end
end

function U.ThemeBackdrop(widget, fill, border)
    U.ThemeColor(widget, 'SetBackdropColor', fill, contrastFill)
    U.ThemeColor(widget, 'SetBackdropBorderColor', border, contrastBorder)
end

function U.ClearTheme(widget)
    colors[widget] = nil
end

function U.StyleField(widget)
    widget:SetBackdrop(fieldBackdrop)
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
    edit.uiFieldStyled = true
    U.TextTone(edit, 'ink', {1, 1, 1, 1})
    edit:SetTextInsets(7, 7, 0, 0)
    edit:SetJustifyH('LEFT')
    edit:SetJustifyV('MIDDLE')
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

function U.SliderThumb(slider, width, height)
    slider:SetThumbTexture(white)
    local thumb = slider:GetThumbTexture()
    thumb:SetSize(width, height)
    U.ThemeColor(thumb, 'SetVertexColor', {.70, .88, .96, 1}, {1, .93, .67, 1})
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
    U.SliderThumb(slider, width, 24)
    U.StyleField(slider)
end

function U.ClearNumericError(edit)
    if not edit.uiNumericError then return end
    edit.uiNumericError = nil
    U.TextTone(edit, 'ink', {1, 1, 1, 1})
    updateEditBorder(edit)
end

function U.BindNumber(edit, commit, restore)
    edit:HookScript('OnEditFocusGained', U.ClearNumericError)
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
    edit:HookScript('OnHide', U.ClearNumericError)
end

function U.BindSliderRelease(slider, onBegin, onFinish)
    local holding
    local function finish(control, apply)
        if not holding then return end
        holding = nil
        control:SetScript('OnUpdate', nil)
        onFinish(control, apply)
    end
    slider:SetScript('OnMouseDown', function(self, button)
        if button ~= 'LeftButton' then return end
        holding = true
        onBegin()
        if IsMouseButtonDown then
            self:SetScript('OnUpdate', function(control)
                if not IsMouseButtonDown('LeftButton') then finish(control, true) end
            end)
        end
    end)
    slider:SetScript('OnMouseUp', function(self, button)
        if button == 'LeftButton' then finish(self, true) end
    end)
    slider:SetScript('OnHide', function(self) finish(self, false) end)
end
