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
    if editor and not editor.moving then editor:SetScale(E.GetConfigScale()) end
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
    w:SetMovable(true)
    w:SetDontSavePosition(true)
    w:EnableMouse(true)
    w:SetClampedToScreen(true)
    E.CPA.SetArrangementPanelAppearance(w)
    w.title=U.Text(w,'',12,-7,16)
    w.title:SetHeight(23)
    w.title:SetTextColor(1,.86,.56,1)
    if w.title.SetWordWrap then w.title:SetWordWrap(false)end
    U.Divider(w,'TOP',-33,8,.72)
    w.close=CreateFrame('Button',nil,w,'UIPanelCloseButton')
    w.close:SetPoint('TOPRIGHT',w,'TOPRIGHT',2,2)
    w.close:SetScript('OnClick',I.CloseActionBarEditor)
    w.openSettings=E.ConfigReturnButton(w,function()return 'actionBars','action_layout'end)
    w.openSettings:SetPoint('TOPRIGHT',w,'TOPRIGHT',-65,-7)
    w.title:SetWidth(WIDTH-12-65-w.openSettings:GetWidth()-6)
    w:RegisterForDrag('LeftButton')
    w:SetScript('OnDragStart',function(self)
        self.moving=true
        self:StartMoving()
    end)
    local function stopMoving(self)
        if not self.moving then return end
        self:StopMovingOrSizing()
        self.moving=nil
        self.userPlaced=true
        I.ApplyActionBarEditorScale()
    end
    w:SetScript('OnDragStop',stopMoving)
    w:SetScript('OnHide',function(self)
        stopMoving(self)
        E.HideChoiceMenu()
        E.HideConfigTooltip(self)
    end)
    UISpecialFrames=UISpecialFrames or {}
    UISpecialFrames[#UISpecialFrames+1]=w:GetName()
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
    w:Show()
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
