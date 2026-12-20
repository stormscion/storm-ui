-- The pager uses Blizzard's existing page state. Pinned pages keep native
-- action slots and use the native secure button template when needed.
do
local E=EpochModsStormscion
local I,C=E.Interface,E.CPA
if not I or not C then return end

local P={buttons={},pages={}}
I.ActionPages=P
local prowlPage=8
local specialBar='[vehicleui][bonusbar:5]'
local function prowlClause()
    local cat=GetSpellInfo and GetSpellInfo(768)
    if cat and GetNumShapeshiftForms and GetShapeshiftFormInfo then
        for index=1,GetNumShapeshiftForms() do
            local _,name=GetShapeshiftFormInfo(index)
            if name==cat then return ('[stance:%d,stealth,nobonusbar:5]'):format(index)end
        end
    end
    return '[bonusbar:1,stealth][bonusbar:2,stealth]'
end
function P.ProwlBindingCondition()
    if P.prowlFrame and P.prowlFrame.pageActive then
        return specialBar..' blocked; '..P.prowlFrame.prowlClause..' '..prowlPage
    end
end
function P.ActiveProwlClause()
    if P.prowlFrame and P.prowlFrame.pageActive then return P.prowlFrame.prowlClause end
end
function P.CanUseProwlPage()
    return UnitClass and select(2,UnitClass('player'))=='DRUID'
        and BonusActionBarFrame and BonusActionButton1 and ActionButton_Update
        and RegisterStateDriver and UnregisterStateDriver and SecureHandlerWrapScript
        and SecureHandlerSetFrameRef and SetOverrideBindingClick and ClearOverrideBindings
        and GetBindingKey and GetBindingAction
end
local stock={[3]='MultiBarRight',[4]='MultiBarLeft',[5]='MultiBarBottomRight',[6]='MultiBarBottomLeft'}
local nativeOrder={6,5,3,4}
local nativeFlags={}
local switchingNative
local WHITE=[[Interface\Buttons\WHITE8X8]]
local pager,bindingOwner
local boundKeys={}
local function get(key,default)return C.Get('interface','actionLayout.'..key,default)end
local function on(value)return value==true or value==1 or value=='1'end
local function requested(page)
    return get('detached.'..page,false)==true
end
local function nativeShown(page)
    local frame=stock[page] and _G[stock[page]]
    return frame and frame:IsShown()
end
local function nativeEnabled(page)
    for i,slot in ipairs(nativeOrder)do
        if slot==page then
            local value=_G['SHOW_MULTI_ACTIONBAR_'..i]
            if value~=nil or SetActionBarToggles then return on(value)end
            return not not nativeShown(page)
        end
    end
    return false
end
function P.PageEnabled(page)
    local choice=get('pageEnabled.'..page)
    if choice~=nil then return choice end
    return requested(page) or nativeEnabled(page)
end
function P.RememberPageEnabled(page)
    if get('pageEnabled.'..page)==nil then C.Set('interface','actionLayout.pageEnabled.'..page,P.PageEnabled(page))end
end
local function inVehicle()
    local active=UnitHasVehicleUI and UnitHasVehicleUI('player')
    return active==true or active==1
end
function P.WantsPager()
    return GetActionBarPage and ChangeActionBarPage and get('showPager',false)==true
end
function P.ShowPage(page)
    return P.PageEnabled(page) and (page==2 or requested(page)) and not nativeShown(page) and not inVehicle()
end
function P.NativeBarEnabled(page)
    if get('pageEnabled.'..page)~=nil then return P.PageEnabled(page) and not requested(page) end
    return nativeEnabled(page)
end
function P.UpdatingNativeBars()return switchingNative end
function P.ApplyNativeBars(active)
    if switchingNative or InCombatLockdown() or inVehicle() or not(SetActionBarToggles and MultiActionBar_Update)then return end
    local changed=false
    for i,page in ipairs(nativeOrder)do
        local key='SHOW_MULTI_ACTIONBAR_'..i
        local current=on(_G[key])
        local owned=nativeFlags[page]
        local desired=current
        if active and get('pageEnabled.'..page)~=nil then
            if not owned then owned={original=current};nativeFlags[page]=owned
            elseif current~=owned.applied then owned.original=current end
            desired=P.NativeBarEnabled(page);owned.applied=desired
        elseif owned then
            if current==owned.applied then desired=owned.original end
            nativeFlags[page]=nil
        end
        if desired~=current or not desired and _G[key]=='0' then _G[key]=desired and 1 or nil;changed=true end
    end
    if changed then
        switchingNative=true
        SetActionBarToggles(SHOW_MULTI_ACTIONBAR_1,SHOW_MULTI_ACTIONBAR_2,SHOW_MULTI_ACTIONBAR_3,SHOW_MULTI_ACTIONBAR_4,ALWAYS_SHOW_MULTIBARS)
        MultiActionBar_Update()
        if UIParent_ManageFramePositions then UIParent_ManageFramePositions()end
        if active and GetActionBarPage and ChangeActionBarPage and nativeShown(GetActionBarPage())then ChangeActionBarPage(1)end
        switchingNative=nil
    end
end

local function available(page,custom)
    if page==1 then return true end
    if custom and get('paging.pages.'..page,true)==false then return false end
    if custom and P.PageEnabled(page) and (page==2 or requested(page)) and (P.ShowPage(page) or nativeShown(page)) then return false end
    if not custom and (requested(page) and P.PageEnabled(page) or page==2 and P.ShowPage(page))then return false end
    return not nativeShown(page) and (not VIEWABLE_ACTION_BAR_PAGES or VIEWABLE_ACTION_BAR_PAGES[page])
end
local function nextPage(current,direction,custom)
    local count=math.min(NUM_ACTIONBAR_PAGES or 6,6)
    for offset=1,count-1 do
        local page=(current-1+direction*offset)%count+1
        if available(page,custom)then return page end
    end
end
local function step(direction)
    if InCombatLockdown()then return end
    if inVehicle()then return end
    local page=nextPage(GetActionBarPage(),direction,pager and pager.customCycle)
    if page then ChangeActionBarPage(page)end
end
local click=([=[
    if down or self:GetParent():GetAttribute('state-context')=='blocked'
        or SecureCmdOptionParse(%q) then return false end
    local page=GetActionBarPage()
    self:SetAttribute('action',self:GetAttribute('from'..page) or page)
    return nil,true
]=]):format(specialBar..' blocked')
local function updateNumber()
    if pager then pager.number:SetText(GetActionBarPage())end
end
local function buildPager()
    local secure=type(SecureHandlerWrapScript)=='function'
    local f=CreateFrame('Frame','StormUIActionPager',UIParent,secure and 'SecureHandlerBaseTemplate' or nil)
    f.arrows={}
    f:SetSize(23,45)
    f:SetClampedToScreen(true)
    f:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
    f:SetBackdropColor(.09,.076,.059,.92)
    f:SetBackdropBorderColor(.52,.43,.28,1)
    f.number=f:CreateFontString(nil,'OVERLAY')
    f.number:SetPoint('CENTER',f,'CENTER')
    f.number:SetTextColor(1,.83,.44)
    C.Font(f.number,13,'OUTLINE')
    for _,direction in ipairs({1,-1})do
        local up=direction==1
        local button=CreateFrame('Button',up and'StormUIActionPageNext'or'StormUIActionPagePrevious',f,secure and 'SecureActionButtonTemplate' or nil)
        button:SetSize(18,15)
        button:SetPoint(up and'TOP'or'BOTTOM',f,up and'TOP'or'BOTTOM',0,up and -1 or 1)
        local path=[[Interface\MainMenuBar\UI-MainMenu-Scroll]]..(up and'Up'or'Down')..'Button-'
        button:SetNormalTexture(path..'Up')
        button:SetPushedTexture(path..'Down')
        button:SetHighlightTexture(path..'Highlight','ADD')
        if secure then
            button:RegisterForClicks('LeftButtonUp')
            button:SetAttribute('type','actionbar')
            SecureHandlerWrapScript(button,'OnClick',f,click)
            f.arrows[direction]=button
        else button:SetScript('OnClick',function()step(direction)end)end
    end
    f:EnableMouseWheel(true)
    f:SetScript('OnMouseWheel',function(_,delta)if delta~=0 then step(delta>0 and 1 or -1)end end)
    f:SetScript('OnEvent',updateNumber)
    return f
end
local function bindPager(active)
    if not(SetOverrideBindingClick and ClearOverrideBindings and GetBindingKey)then return end
    local buttons=pager and pager.arrows
    local desired={}
    if active and buttons and buttons[1] and buttons[-1] then
        for _,direction in ipairs({1,-1})do
            local command=direction==1 and'NEXTACTIONPAGE'or'PREVIOUSACTIONPAGE'
            local name=buttons[direction]:GetName()
            for _,key in ipairs({GetBindingKey(command)})do
                local binding=GetBindingAction and GetBindingAction(key,true)
                if not binding or binding=='' or binding=='NONE' or binding==command
                    or binding=='CLICK '..(boundKeys[key] or name)..':LeftButton' then desired[key]=name end
            end
        end
    end
    local changed=false
    for key,name in pairs(desired)do if boundKeys[key]~=name then changed=true;break end end
    if not changed then for key in pairs(boundKeys)do if not desired[key]then changed=true;break end end end
    if not changed then return end
    bindingOwner=bindingOwner or CreateFrame('Frame',nil,UIParent)
    ClearOverrideBindings(bindingOwner)
    for key,name in pairs(desired)do SetOverrideBindingClick(bindingOwner,false,key,name,'LeftButton')end
    boundKeys=desired
end

local buttonLooks={}
local actionCursor={spell=true,item=true,macro=true,action=true,companion=true,equipmentset=true}
local function resetAlpha(state,key)
    local region=state[key]
    if region and region:GetAlpha()==0 then region:SetAlpha(state[key..'Alpha'])end
    state[key]=nil;state[key..'Alpha']=nil
end
local function mask(state,key,region,hidden)
    if state[key] and (not hidden or state[key]~=region)then resetAlpha(state,key)end
    if not hidden or not region or not region.GetAlpha then return end
    local alpha=region:GetAlpha()
    if state[key]~=region or alpha~=0 then state[key]=region;state[key..'Alpha']=alpha end
    if alpha~=0 then region:SetAlpha(0)end
end
local function applyCount(button,state)
    local name=button:GetName()
    local count=button.Count or name and _G[name..'Count']
    mask(state,'count',count,state.stacks)
end
local function carryingAction()
    return (E.Macros and E.Macros.dragging) or (GetCursorInfo and actionCursor[GetCursorInfo()])
end
local function updateButton(button,state,carrying)
    applyCount(button,state)
    local hasAction=button.action and HasAction and HasAction(button.action)
    local rim=button.GetNormalTexture and button:GetNormalTexture()
    local hiddenGrid=state.grid==false and not hasAction and not carrying
    mask(state,'rim',rim,(state.detached and hasAction) or hiddenGrid)
    if InCombatLockdown() or not HasAction then return end
    local current=button:GetAttribute('showgrid') or 0
    local wantsGrid=state.grid or carrying
    if wantsGrid and not state.addedGrid then
        button:SetAttribute('showgrid',current+1);state.addedGrid=true
    elseif not wantsGrid and state.addedGrid then
        button:SetAttribute('showgrid',math.max(0,current-1));state.addedGrid=nil
    end
    if hasAction or button:GetAttribute('statehidden') then return end
    if hiddenGrid then
        if button:IsShown()then button:Hide();state.hiddenGrid=true end
    elseif (button:GetAttribute('showgrid') or 0)>0 then
        if not button:IsShown()then button:Show()end
        state.hiddenGrid=nil
    elseif state.hiddenGrid or state.detached or state.grid~=nil then
        if button:IsShown()then button:Hide()end
    end
end
local function refreshLook(button)
    local state=buttonLooks[button]
    if state then updateButton(button,state,carryingAction())end
end
if hooksecurefunc then
    if ActionButton_UpdateCount then
        hooksecurefunc('ActionButton_UpdateCount',function(button)
            local state=buttonLooks[button];if state then applyCount(button,state)end
        end)
    end
    for _,fn in ipairs({'ActionButton_Update','BonusActionButton_Update','ActionButton_ShowGrid','ActionButton_HideGrid'})do
        if _G[fn]then hooksecurefunc(fn,refreshLook)end
    end
end
local function clearButtonLook(button,state)
    resetAlpha(state,'count');resetAlpha(state,'rim')
    if not InCombatLockdown()and HasAction and (state.addedGrid or state.hiddenGrid)then
        if state.addedGrid then
            button:SetAttribute('showgrid',math.max(0,(button:GetAttribute('showgrid')or 0)-1))
        end
        if not HasAction(button.action or 0)and not button:GetAttribute('statehidden') and button:IsVisible() then
            if (button:GetAttribute('showgrid')or 0)==0 then button:Hide()end
        elseif state.hiddenGrid and (button:GetAttribute('showgrid')or 0)>0 and not button:GetAttribute('statehidden')then button:Show()end
    end
    buttonLooks[button]=nil
end
function P.ApplyButtonLooks(active,group,buttons,detached)
    local grid=get('showEmpty',false)
    local perBar=get(group..'.emptySlots',1)
    if perBar==2 then grid=true elseif perBar==3 then grid=false end
    local stacks=active and get('hideStacks',false)==true
    local carrying=active and buttons[1] and carryingAction()
    for _,entry in ipairs(buttons)do
        local button=entry[1]
        local state=buttonLooks[button]
        if active then
            state=state or {};buttonLooks[button]=state
            state.grid,state.detached,state.stacks=grid,detached,stacks
            updateButton(button,state,carrying)
        elseif state then clearButtonLook(button,state)end
    end
end
function P.RefreshButtonLooks()
    if not next(buttonLooks)then return end
    local carrying=carryingAction()
    for button,state in pairs(buttonLooks)do updateButton(button,state,carrying)end
end
function P.ApplyPager(active,host,vertical,scale)
    if InCombatLockdown()then return end
    local custom=active and host and get('paging.enabled',false)==true
    local visible=active and P.WantsPager() and not inVehicle()
    if not visible and not custom then
        bindPager(false)
        if pager then
            if pager.watchingVehicle and UnregisterStateDriver then
                UnregisterStateDriver(pager,'visibility');pager.watchingVehicle=false
            end
            pager:Hide();pager:UnregisterEvent('ACTIONBAR_PAGE_CHANGED')
        end
        return
    end
    if custom and not inVehicle() and not available(GetActionBarPage(),true)then ChangeActionBarPage(1)end
    local alternate=BonusActionButton12 and BonusActionButton12:IsVisible() and BonusActionButton12
    local anchor=host or alternate or ActionButton12 or ActionButton1
    if not anchor then return end
    pager=pager or buildPager()
    pager.customCycle=not not custom
    for direction,button in pairs(pager.arrows)do
        for page=1,math.min(NUM_ACTIONBAR_PAGES or 6,6) do
            local key='from'..page
            local destination=nextPage(page,direction,custom)
            if destination~=button:GetAttribute(key)then button:SetAttribute(key,destination)end
        end
    end
    bindPager(custom)
    if RegisterStateDriver and not pager.watchingContext then
        RegisterStateDriver(pager,'context',specialBar..' blocked; normal');pager.watchingContext=true
    end
    if not visible then
        if pager.watchingVehicle and UnregisterStateDriver then
            UnregisterStateDriver(pager,'visibility');pager.watchingVehicle=false
        end
        if not pager.pagingOnly then
            pager.pagingOnly=true
            pager:SetAlpha(0);pager:EnableMouseWheel(false)
            for _,button in pairs(pager.arrows)do button:EnableMouse(false)end
        end
        pager:UnregisterEvent('ACTIONBAR_PAGE_CHANGED');pager:Show()
        return
    end
    if pager.pagingOnly then
        pager.pagingOnly=nil
        pager:SetAlpha(1);pager:EnableMouseWheel(true)
        for _,button in pairs(pager.arrows)do button:EnableMouse(true)end
    end
    pager:SetScale(scale or 1)
    pager:ClearAllPoints()
    if vertical then pager:SetPoint('TOP',anchor,'BOTTOM',0,-4)
    else pager:SetPoint('LEFT',anchor,'RIGHT',4,0)end
    pager:RegisterEvent('ACTIONBAR_PAGE_CHANGED')
    if RegisterStateDriver and not pager.watchingVehicle then
        RegisterStateDriver(pager,'visibility','[vehicleui] hide; show');pager.watchingVehicle=true
    end
    updateNumber();pager:Show()
    return pager
end

local function updateProwlHotkey(button)
    local index=button.stormProwlIndex
    if not index then return end
    local label=_G[button:GetName()..'HotKey']
    if not label then return end
    local key=GetBindingKey('ACTIONBUTTON'..index)
    local text=key and GetBindingText and GetBindingText(key,'KEY_',1)
    if text and text~='' then
        label:SetText(text);label:SetPoint('TOPLEFT',button,'TOPLEFT',-2,-2);label:Show()
        local actions=E.Interface and E.Interface.ActionsErrors
        if actions and actions.FitHotkey then actions.FitHotkey(button)end
    end
end
local function createPage(page,prowl)
    local frame=CreateFrame('Frame',nil,UIParent)
    frame:Hide()
    frame:SetPoint('CENTER',UIParent,'CENTER',0,-86-(page-2)*43)
    frame:SetSize(12*40-4,36)
    for index=1,12 do
        local name=(prowl and 'StormUIProwlButton' or 'StormUIActionPage'..page..'Button')..index
        local button=CreateFrame('CheckButton',name,frame,'ActionBarButtonTemplate')
        button:SetID(0)
        button:SetAttribute('action',(page-1)*12+index)
        button:SetAttribute('showgrid',0)
        button:SetPoint('LEFT',frame,'LEFT',(index-1)*40,0)
        if ActionButton_UpdateAction then ActionButton_UpdateAction(button)
        else ActionButton_Update(button)end
        if prowl then
            button.stormProwlIndex=index
            updateProwlHotkey(button)
        end
        P.buttons[#P.buttons+1]=button
        local presentation=E.PlayerFrame and E.PlayerFrame.Presentation
        if presentation and presentation.TrackActionWidget then presentation.TrackActionWidget(button,prowl and 'main' or 'page'..page)end
        if E.Cooldowns and E.Cooldowns.RegisterDetachedAction then E.Cooldowns.RegisterDetachedAction(button)end
    end
    return frame
end

function P.ApplyProwlPage(wanted)
    if InCombatLockdown() then return end
    wanted=not not (wanted and P.CanUseProwlPage())
    local frame=P.prowlFrame
    if wanted and not frame then
        frame=createPage(prowlPage,true)
        frame:SetFrameStrata(BonusActionBarFrame:GetFrameStrata())
        frame:SetFrameLevel(BonusActionBarFrame:GetFrameLevel())
        P.prowlFrame=frame
        if ActionButton_UpdateHotkeys then hooksecurefunc('ActionButton_UpdateHotkeys',updateProwlHotkey)end
    end
    local clause=wanted and prowlClause()
    if not frame or (wanted==(frame.pageActive==true) and (not wanted or frame.prowlClause==clause))then return end
    frame.pageActive=wanted
    if wanted then
        frame.prowlClause=clause
        RegisterStateDriver(frame,'visibility',specialBar..' hide; '..clause..' show; hide')
        if I.ActionsErrors and I.ActionsErrors.RefreshLabels then I.ActionsErrors.RefreshLabels()end
    else
        UnregisterStateDriver(frame,'visibility')
        frame:Hide()
    end
    return true
end

function P.ApplyPages(active)
    if InCombatLockdown() or not ActionButton_Update then return end
    local count=math.min(NUM_ACTIONBAR_PAGES or 6,6)
    for page=2,count do
        local frame=P.pages[page]
        local wanted=active and P.ShowPage(page)
        if wanted and not frame then frame=createPage(page);P.pages[page]=frame end
        if frame then
            if wanted and not frame.pageActive then
                frame:Show()
                if RegisterStateDriver then RegisterStateDriver(frame,'visibility','[vehicleui] hide; show')end
                frame.pageActive=true
                if GetActionBarPage and ChangeActionBarPage and GetActionBarPage()==page then ChangeActionBarPage(1)end
            elseif not wanted and frame.pageActive then
                if UnregisterStateDriver then UnregisterStateDriver(frame,'visibility')end
                frame:Hide();frame.pageActive=false
            end
        end
    end
end
end
