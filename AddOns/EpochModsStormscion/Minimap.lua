-- Optional LibDBIcon integration with an original-3.3.5 fallback.
local E = EpochModsStormscion
if not E then return end
local NAME = "EpochModsStormscion"
local ICON = "Interface\\Icons\\Trade_Engineering"
local state = {ready=false}
local function updateBadge()
    local button=E.minimapButton
    if not button then return end
    if not state.badge then
        local badge=CreateFrame('Frame',nil,button)
        badge:SetSize(16,16);badge:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',1,-1)
        badge:EnableMouse(false)
        local rim=badge:CreateTexture(nil,'BACKGROUND')
        rim:SetAllPoints();rim:SetTexture(1,.76,.16,1)
        local icon=badge:CreateTexture(nil,'ARTWORK')
        icon:SetSize(14,14);icon:SetPoint('CENTER');icon:SetTexCoord(.08,.92,.08,.92)
        badge.icon=icon;state.badge=badge
    end
    if state.queuedSet then
        state.badge.icon:SetTexture(state.queuedIcon or ICON)
        state.badge:Show()
    else state.badge:Hide()end
end
function E.SetGearRackMinimapIcon(name,texture,queued,queuedIcon)
    state.equippedSet=name
    state.queuedSet,state.queuedIcon=queued,queuedIcon
    updateBadge()
    texture=texture or ICON
    if texture==state.iconTexture then return end
    state.iconTexture=texture
    if state.broker then state.broker.icon=texture
    elseif state.icon then state.icon:SetTexture(texture)end
end
local function settings()
    EpochModsStormscionDB = EpochModsStormscionDB or {}
    local db = EpochModsStormscionDB.minimap
    if type(db) ~= "table" then db = {}; EpochModsStormscionDB.minimap = db end
    if type(db.minimapPos) ~= "number" then db.minimapPos = 225 end
    if db.hide == nil then db.hide = false end
    return db
end
local function arrangeFrames()
    if not E.Setup then return end
    local ok,message=E.Setup.StartArrangement()
    if not ok and message then E.Print(message)end
end
local function openSettings(page,section)
    if E.OpenConfig()==false or not E.configWindow then return end
    if section then E.SelectConfigSection(page,section)
    else E.SelectConfigPage(page)end
end
local function minimapLayout()
    return E.Interface and E.Interface.Minimap
end
local quickActions={arrange=arrangeFrames,
    showMinimap=function()
        local map=minimapLayout()
        if map and map.SetHidden then map.SetHidden(false)end
    end,
    settings=function()E.OpenConfig()end,
    actionbars=function()openSettings('actionBars','action_layout')end,
    playerframe=function()openSettings('playerframe')end,
    nearby=function()E.Nearby.ToggleMenu()end,
    lootRolls=function()E.TextDisplays.Rolls.Toggle()end,
    resources=function()openSettings('resources')end,
    combatText=function()openSettings('combatText')end,
    reload=function()if not InCombatLockdown()then ReloadUI()end end}
local arrangeOption={value='arrange',label='Arrange frames',icon=[[Interface\Icons\INV_Misc_Spyglass_03]],disabled=InCombatLockdown}
local reloadOption={value='reload',label='Reload UI',icon=[[Interface\Icons\Spell_Nature_TimeStop]],disabled=InCombatLockdown}
local quickOptions={
    {value='settings',label='Settings',icon=[[Interface\Icons\Trade_Engineering]]},
    arrangeOption,
    {value='actionbars',label='Action Bars',module='actionBars',settingsModule='interface',feature='actionLayout.enabled',icon=[[Interface\Icons\Ability_Warrior_SavageBlow]]},
    {value='playerframe',label='Unit Frames',module='playerframe',icon=[[Interface\Icons\INV_Misc_GroupLooking]]},
    {value='resources',label='Resources',module='resources',icon=[[Interface\Icons\INV_Potion_76]]},
    {value='combatText',label='Combat Text',module='combatText',icon=[[Interface\Icons\Ability_CriticalStrike]]},
    {value='reload',label='Reload UI',separator=true,icon=[[Interface\Icons\Spell_Nature_TimeStop]],disabled=function()return InCombatLockdown()end},
}
local function quickMenuOpen()
    return state.quickMenu and state.quickAnchor and state.quickMenu.anchor==state.quickAnchor and state.quickMenu:IsShown()
end
local function closeQuickMenu()
    if quickMenuOpen()then E.HideChoiceMenu()end
end
function E.ToggleMinimapArrangement()
    local setup=E.Setup
    if not setup or InCombatLockdown()then return end
    closeQuickMenu()
    if GameTooltip then GameTooltip:Hide()end
    if setup.globalLayout then
        local ok,message=setup.Finish(true)
        if not ok and message then E.Print(message)end
    elseif setup.layoutEditing then E.OpenSetup()
    else arrangeFrames()end
end
function E.OpenQuickMenu(anchor,minimap,hover)
    if not anchor or not E.ResourceChoiceMenu then return end
    local onMinimap=minimap or anchor==E.minimapButton
    if GameTooltip then GameTooltip:Hide()end
    local options={}
    local rack=E.ItemRackIntegration
    if onMinimap then
        if rack then rack.AppendMinimapSets(options)end
        if E.Nearby then
            options[#options+1]={value='nearby',label='Nearby targets',icon=[[Interface\Icons\Ability_Hunter_EagleEye]],separator=#options>0}
        end
        if E.TextDisplays and E.TextDisplays.Rolls and E.TextDisplays.Rolls.enabled then
            options[#options+1]={value='lootRolls',label='Loot rolls',icon=[[Interface\Buttons\UI-GroupLoot-Dice-Up]],separator=not E.Nearby and #options>0}
        end
        options[#options+1]={heading=true,label='Interface',separator=#options>0}
        local map=minimapLayout()
        if map and map.IsHidden and map.IsHidden()then
            options[#options+1]={value='showMinimap',label='Show minimap',disabled=InCombatLockdown}
        end
        options[#options+1]=arrangeOption
        options[#options+1]=reloadOption
    else
        for _,option in ipairs(quickOptions)do
            if not option.module or E.ModuleEnabled(option.module)
            and(not option.feature or E.CPA.Get(option.settingsModule or option.module,option.feature,false))then
                options[#options+1]=option
            end
        end
    end
    state.quickAnchor=anchor
    state.quickMenu=E.ResourceChoiceMenu(anchor,options,nil,function(value)
        local action=quickActions[value]
        if action then action()
        elseif rack and value=='gearCancel'then rack.CancelMinimapSet()
        elseif rack and type(value)=='string'and value:sub(1,5)=='gear:'then rack.EquipMinimapSet(value:sub(6))end
    end,onMinimap and {minimap=true,hover=hover}or true)
end
local function toggleConfig(button, mouseButton)
    if mouseButton == "RightButton" then
        E.ToggleMinimapArrangement()
        return
    end
    if mouseButton ~= "LeftButton" then return end
    closeQuickMenu()
    if E.configWindow and E.configWindow:IsShown() then E.configWindow:Hide()
    elseif E.OpenConfig then E.OpenConfig() end
end
local function tooltip(ttp)
    ttp:AddLine("Storm UI", 1, 0.82, 0)
    if state.equippedSet then ttp:AddLine("Equipped set: "..state.equippedSet,1,.86,.56)end
    if state.queuedSet then ttp:AddLine("Queued set: "..state.queuedSet,1,.76,.16)end
    local queued=E.ItemRackIntegration and E.ItemRackIntegration.queuedSet
    if queued then ttp:AddLine('Queued set: '..queued.name,.72,.84,1)end
    ttp:AddLine("Left-click to open or close settings.", 1, 1, 1)
    ttp:AddLine("Right-click to arrange or lock frames.", 1, 1, 1)
    ttp:AddLine("Hover for equipment sets and quick actions.", .7, .7, .7)
    if not state.docked then
        ttp:AddLine("Drag to move around the minimap.", 0.7, 0.7, 0.7)
    end
end
local function position(button)
    if state.docked then
        button:ClearAllPoints()
        button:SetPoint("RIGHT", MinimapZoneTextButton, "LEFT", 0, 0)
        return
    end
    local angle = math.rad(settings().minimapPos)
    local radius = Minimap:GetWidth() / 2 + 10
    local x,y=math.cos(angle),math.sin(angle)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x*radius, y*radius)
end
local function refreshPosition()
    if E.minimapButton and (state.docked or state.button)then position(E.minimapButton)end
    if not state.docked and state.library and state.library.Refresh then state.library:Refresh(NAME,settings())end
end
function E.RefreshMinimapLauncherVisibility()
    local button,map=E.minimapButton,minimapLayout()
    if not button then return end
    local dock=MinimapZoneTextButton and map and map.IsHidden and map.IsHidden()or false
    if dock==(state.docked~=nil)then return end
    closeQuickMenu()
    if dock then
        local saved={parent=button:GetParent(),level=button:GetFrameLevel(),points={}}
        for i=1,button:GetNumPoints()do saved.points[i]={button:GetPoint(i)}end
        state.docked=saved
        button:RegisterForDrag()
        button:SetScript("OnUpdate",nil)
        button:SetParent(MinimapZoneTextButton)
        button:SetFrameLevel(MinimapZoneTextButton:GetFrameLevel()+1)
        position(button)
    else
        local saved=state.docked
        state.docked=nil
        button:SetParent(saved.parent)
        button:SetFrameLevel(saved.level)
        button:RegisterForDrag("LeftButton")
        button:ClearAllPoints()
        for _,point in ipairs(saved.points)do button:SetPoint(unpack(point))end
        refreshPosition()
    end
end
local function atan2(y, x)
    if math.atan2 then return math.atan2(y,x) end
    if x > 0 then return math.atan(y/x) end
    if x < 0 then return math.atan(y/x) + (y >= 0 and math.pi or -math.pi) end
    return y > 0 and math.pi/2 or (y < 0 and -math.pi/2 or 0)
end
local function drag(button)
    if state.docked then return end
    local x,y = GetCursorPosition()
    local cx,cy = Minimap:GetCenter()
    if not cx or not cy then return end
    local scale = Minimap:GetEffectiveScale()
    if not scale or scale <= 0 then return end
    settings().minimapPos = math.deg(atan2(y/scale-cy, x/scale-cx)) % 360
    position(button)
end
local function fallback()
    if not Minimap then return end
    local b = CreateFrame("Button", "EpochModsStormscionMinimapButton", Minimap)
    b:SetSize(32,32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(Minimap:GetFrameLevel()+5)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local icon = b:CreateTexture(nil,"BACKGROUND")
    icon:SetTexture(state.iconTexture or ICON)
    state.icon=icon
    icon:SetSize(20,20)
    icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    icon:SetTexCoord(0.08,0.92,0.08,0.92)
    local border = b:CreateTexture(nil,"OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54,54)
    border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    b:SetScript("OnClick", toggleConfig)
    b:SetScript("OnDragStart", function(self)
        if state.docked then return end
        closeQuickMenu()
        if GameTooltip then GameTooltip:Hide() end
        self:SetScript("OnUpdate", drag)
        drag(self)
    end)
    b:SetScript("OnDragStop", function(self)
        drag(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        tooltip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    position(b)
    state.button = b
    E.minimapButton = b
end
function E.SetMinimapShown(shown)
    settings().hide = not shown
    if not shown then closeQuickMenu()end
    if state.library then
        if shown then state.library:Show(NAME) else state.library:Hide(NAME) end
    elseif state.button then
        if shown then state.button:Show()
        else state.button:SetScript("OnUpdate", nil); state.button:Hide() end
    end
end
local function initialize()
    if state.ready then return end
    state.ready = true
    local db = settings()
    local broker = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
    local icon = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)
    if broker and icon and broker.NewDataObject and icon.Register and icon.Show and icon.Hide then
        local object = broker:NewDataObject(NAME, {type="launcher",text="Storm UI",
            icon=state.iconTexture or ICON,OnClick=toggleConfig,OnTooltipShow=tooltip})
        state.broker=object
        icon:Register(NAME, object, db)
        state.library = icon
        E.minimapButton = icon.GetMinimapButton and icon:GetMinimapButton(NAME)
            or icon.objects and icon.objects[NAME] or _G["LibDBIcon10_"..NAME]
    else fallback() end
    local launcher=E.minimapButton
    if launcher then
        updateBadge()
        state.events:RegisterEvent('PLAYER_REGEN_DISABLED')
        launcher:HookScript('OnEnter',function(self)
            if not InCombatLockdown()and not quickMenuOpen()then E.OpenQuickMenu(self,true,true)end
        end)
        launcher:HookScript('OnHide',function(self)
            if state.quickAnchor==self then closeQuickMenu()end
        end)
        if state.library then launcher:HookScript('OnDragStart',closeQuickMenu)end
    end
    E.SetMinimapShown(not db.hide)
    E.RefreshMinimapLauncherVisibility()
    if MainMenuMicroButton and MainMenuMicroButton.HookScript then
        MainMenuMicroButton:HookScript('OnMouseUp',function(self,button)
            if button=='RightButton' then E.OpenQuickMenu(self)end
        end)
    end
    if hooksecurefunc and UnitPopup_ShowMenu and PlayerFrameDropDown and UIDropDownMenu_AddButton then
        hooksecurefunc('UnitPopup_ShowMenu',function(menu,which,unit)
            if menu~=PlayerFrameDropDown or which~='SELF'or unit~='player'
                or (UIDROPDOWNMENU_MENU_LEVEL or 1)~=1 or InCombatLockdown()or not E.Setup then return end
            UIDropDownMenu_AddButton({text='Arrange frames',notCheckable=true,func=arrangeFrames},1)
        end)
    end
end
local event = CreateFrame("Frame")
state.events=event
event:RegisterEvent("PLAYER_LOGIN")
event:SetScript("OnEvent", function(self, name)
    if name=="PLAYER_LOGIN" then
        self:UnregisterEvent(name)
        initialize()
    elseif name=="PLAYER_REGEN_DISABLED" then
        closeQuickMenu()
    end
end)

local C,I=E.CPA,E.Interface
if not(C and C.schemas and C.schemas.interface and I)then return end

function I.ArrangeMinimap()
    if not E.Setup then return end
    local ok,message=E.Setup.StartArrangement('minimap')
    if not ok and message then E.Print(message)end
end
for _,section in ipairs((C.schemas.minimapControls or C.schemas.interface).sections)do
    if section.id=='minimapLayout'then
        section.fields[#section.fields+1]={type='action',module='interface',method='ArrangeMinimap',label='Arrange minimap',toolbar=true,
            tooltip='Move the minimap or select it to change its scale, opacity and visibility.'}
        break
    end
end
