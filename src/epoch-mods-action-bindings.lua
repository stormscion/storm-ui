-- A temporary, hover-based editor for the client's current binding set.
do
local E=EpochModsStormscion
local I,C=E.Interface,E.CPA
if not I or not C then return end
local WHITE=[[Interface\Buttons\WHITE8X8]]
local bars={
 {'ActionButton','ACTIONBUTTON','Main bar',12},
 {'MultiBarBottomLeftButton','MULTIACTIONBAR1BUTTON','Bottom-left bar',12},
 {'MultiBarBottomRightButton','MULTIACTIONBAR2BUTTON','Bottom-right bar',12},
 {'MultiBarRightButton','MULTIACTIONBAR3BUTTON','Right bar 1',12},
 {'MultiBarLeftButton','MULTIACTIONBAR4BUTTON','Right bar 2',12},
 {'PetActionButton','BONUSACTIONBUTTON','Pet bar',10,GetPetActionInfo},
 {'ShapeshiftButton','SHAPESHIFTBUTTON','Stance bar',10,GetShapeshiftFormInfo},
}
local bindings={}
for _,bar in ipairs(bars)do bindings[bar[1]]=bar end
bindings.BonusActionButton=bars[1]
bindings.StormUIProwlButton=bars[1]
local modifierKeys={LSHIFT=true,RSHIFT=true,LALT=true,RALT=true,LCTRL=true,RCTRL=true,
 SHIFT=true,ALT=true,CTRL=true,UNKNOWN=true}
local banner,halo,target,command,label,restoreConfig,restoreLayout
local hiddenPanel,pending
local emptySlots={}
local slotEvents={'ACTIONBAR_PAGE_CHANGED','ACTIONBAR_SLOT_CHANGED','UPDATE_BONUS_ACTIONBAR',
 'UPDATE_SHAPESHIFT_FORM','UPDATE_STEALTH','PET_BAR_UPDATE','SPELLS_CHANGED','UPDATE_BINDINGS'}
local instruction='Hover a slot and press a key.'
local function buffList()
    local tracker=E.PlayerAuras and E.PlayerAuras.Trackers
    return tracker and tracker.BuffBindings and tracker.BuffBindings()
end
local function buffKeyText(key)
    return key and (GetBindingText and GetBindingText(key,'KEY_',1)or key)
end
local function visible(frame)
    return frame:IsVisible() and (frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() or frame:GetAlpha())>0
end
local function binding(frame)
    if frame.stormBuffID then
        local tracker=E.PlayerAuras and E.PlayerAuras.Trackers
        if tracker and tracker.BuffBinding then return tracker.BuffBinding(frame.stormBuffID)end
        return
    end
    local rack=E.GearRack
    if rack and rack.TrinketBinding then
        local key,name=rack.TrinketBinding(frame)
        if key then return key,name end
    end
    if not E.ModuleEnabled('actionBars')then return end
    local name=frame:GetName()
    if not name then return end
    local prefix,index=name:match('^(%a+)(%d+)$')
    local bar=bindings[prefix]
    if bar then return bar[2]..index,bar[3]..' · '..index end
    local page,button=name:match('^StormUIActionPage(%d+)Button(%d+)$')
    if page then return 'CLICK '..name..':LeftButton','Page '..page..' · '..button end
end
local function slot(frame)
    while frame do
        if visible(frame)then
            local key,name
            if frame.bindSource then key,name=binding(frame.bindSource)
            else key,name=binding(frame)end
            if key then return frame,key,name end
        end
        frame=frame:GetParent()
    end
end
local function canProbe(frame)
    return not frame or frame==WorldFrame or frame==UIParent or frame==MainMenuBarArtFrame
        or frame==MainMenuBarOverlayFrame or frame==MainMenuBar or frame==BonusActionBarFrame
end
local function updateTarget()
    local focused=GetMouseFocus()
    if focused==halo then focused=target and visible(target) and target or WorldFrame end
    local nextTarget,nextCommand,nextLabel=slot(focused)
    if not nextTarget and canProbe(focused) and E.FrameRectInUI then
        local x,y=GetCursorPosition()
        local scale=UIParent:GetEffectiveScale()
        x,y=x/scale,y/scale
        for _,source in ipairs(emptySlots)do
            local l,r,b,t=E.FrameRectInUI(source)
            if l and x>=l and x<=r and y>=b and y<=t then
                nextTarget=source;nextCommand,nextLabel=binding(source);break
            end
        end
    end
    if nextTarget==target and nextCommand==command then return end
    if pending or target and target.stormBuffID then
        pending=nil
        banner.message:SetText(instruction);banner.message:SetTextColor(.88,.91,.94)
    end
    target,command,label=nextTarget,nextCommand,nextLabel
    banner:EnableKeyboard(target~=nil)
    if target then
        if target.stormBuffID then
            local key=buffKeyText(GetBindingKey(command))
            banner.message:SetText(label..(key and ' · '..key..' · Delete to clear' or ' · Press a key to bind'))
            banner.message:SetTextColor(.88,.91,.94)
        end
        halo:SetFrameLevel((target.bindSource or target.stormBuffID)and math.max(20,target:GetFrameLevel()+2) or 20)
        halo:ClearAllPoints();halo:SetAllPoints(target);halo:Show()
    else halo:Hide()end
end
local function buildHiddenPanel()
    local panel=CreateFrame('Frame',nil,banner)
    panel:SetPoint('TOP',banner,'BOTTOM',0,-4)
    C.SetPanelAppearance(panel,'popup',.94)
    panel.rows={}
    local title=panel:CreateFontString(nil,'OVERLAY')
    title:SetPoint('TOPLEFT',panel,'TOPLEFT',10,-8);C.Font(title,11,'OUTLINE')
    panel.title=title;title:SetTextColor(1,.84,.5)
    return panel
end
local function hiddenRow(index)
    if not hiddenPanel then hiddenPanel=buildHiddenPanel()end
    local row=hiddenPanel.rows[index]
    if row then return row end
    row=CreateFrame('Frame',nil,hiddenPanel);row.buttons={}
    row:SetSize(440,26);row:SetPoint('TOPLEFT',hiddenPanel,'TOPLEFT',10,-25-(index-1)*29)
    row.label=row:CreateFontString(nil,'OVERLAY')
    row.label:SetPoint('LEFT',row,'LEFT');C.Font(row.label,10,'OUTLINE')
    hiddenPanel.rows[index]=row
    return row
end
local function hiddenButton(row,index)
    local button=row.buttons[index]
    if button then return button end
    button=CreateFrame('Button',nil,row)
    button:SetSize(24,24);button:SetPoint('LEFT',row,'LEFT',116+(index-1)*27,0)
    button:EnableMouse(true)
    button:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
    button:SetBackdropColor(.09,.12,.16,1);button:SetBackdropBorderColor(.33,.41,.49,1)
    button.icon=button:CreateTexture(nil,'ARTWORK')
    button.icon:SetPoint('TOPLEFT',button,'TOPLEFT',1,-1);button.icon:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',-1,1)
    button.icon:SetTexCoord(.07,.93,.07,.93)
    button.number=button:CreateFontString(nil,'OVERLAY')
    button.number:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',-2,2);C.Font(button.number,9,'OUTLINE')
    row.buttons[index]=button
    return button
end
local function refreshHiddenSlots()
    local rowCount=0
    for i=#emptySlots,1,-1 do emptySlots[i]=nil end
    -- Buffs keep their own row even while everybody is fully buffed. Never
    -- bind to a transient visual slot that another spell may occupy later.
    local buffs=buffList()
    if buffs then
        for first=1,#buffs,12 do
            rowCount=rowCount+1
            local row=hiddenRow(rowCount)
            row.label:SetText('Auto-buff');row:Show()
            local count=math.min(12,#buffs-first+1)
            for i=1,count do
                local model=buffs[first+i-1]
                local button=hiddenButton(row,i)
                button.bindSource=nil;button.stormBuffID=model.id
                button.icon:SetTexture(model.icon or [[Interface\Icons\INV_Misc_QuestionMark]])
                local cmd=binding(button)
                local key=cmd and buffKeyText(GetBindingKey(cmd))
                if key and I.CompactHotkey then key=I.CompactHotkey(key)end
                button.number:SetText(key and (#key<=4 and key or '*') or '')
                button:Show()
            end
            for i=count+1,#row.buttons do row.buttons[i]:Hide()end
        end
    end
    local buffRows=rowCount
    local function addBar(prefix,title,count,hasSlot)
        local used=0
        local row
        for index=1,count do
            local name=prefix..index
            local source=_G[name]
            local empty=source and not hasSlot and HasAction and not HasAction(source.action or 0)
            if empty and source:GetParent() and visible(source:GetParent()) then
                emptySlots[#emptySlots+1]=source
            end
            if source and (not visible(source) or empty) and (not hasSlot or hasSlot(index))then
                if not row then
                    rowCount=rowCount+1;row=hiddenRow(rowCount);row.label:SetText(title);row:Show()
                end
                used=used+1
                local button=hiddenButton(row,used)
                local icon=_G[name..'Icon']
                local texture=icon and icon:GetTexture() or source.action and GetActionTexture and GetActionTexture(source.action)
                button.stormBuffID=nil;button.bindSource=source;button.icon:SetTexture(texture)
                button.number:SetText(index);button:Show()
            end
        end
        if row then
            for index=used+1,#row.buttons do row.buttons[index]:Hide()end
        end
    end
    if E.ModuleEnabled('actionBars')then
        for _,bar in ipairs(bars)do
            local prefix=bar[1]
            if prefix=='ActionButton'then
                local prowl=I.ActionPages and I.ActionPages.prowlFrame
                if prowl and prowl:IsVisible()then prefix='StormUIProwlButton'
                elseif BonusActionBarFrame and BonusActionBarFrame:IsVisible()then prefix='BonusActionButton'end
            end
            addBar(prefix,bar[3],bar[4],bar[5])
        end
        local pages=I.ActionPages
        if pages then
            for page=2,6 do
                local parent=pages.pages[page]
                if parent and parent.pageActive then addBar('StormUIActionPage'..page..'Button','Page '..page,12)end
            end
        end
    end
    if not hiddenPanel then return end
    for index=rowCount+1,#hiddenPanel.rows do hiddenPanel.rows[index]:Hide()end
    if rowCount>0 then
        hiddenPanel.title:SetText(buffRows>0 and 'Auto-buff · Each key tries its spell first, then unbound buffs.' or 'Hidden action slots')
        local height=32+rowCount*29
        hiddenPanel:SetSize(460,height)
        hiddenPanel:SetScale(math.max(.1,math.min(1,(UIParent:GetWidth()-20)/460,(UIParent:GetHeight()-140)/height)))
        hiddenPanel:Show()
    else hiddenPanel:Hide()end
end
local function clearBuffKeys(bindingSet)
    pending=nil
    local keys={GetBindingKey(command)}
    if #keys==0 then banner.message:SetText(label..' has no shortcut.');return end
    if bindingSet~=1 and bindingSet~=2 then return end
    local saved=true
    for _,key in ipairs(keys)do
        if not SetBinding(key)then saved=false;break end
    end
    if saved then
        local ok,result=pcall(SaveBindings,bindingSet)
        saved=ok and result~=false
    end
    if not saved then
        for _,key in ipairs(keys)do SetBinding(key,command)end
    end
    banner.message:SetText(saved and label..' · Shortcut cleared' or 'Could not clear '..label)
    banner.refreshSlots=true
end
local function stop(openConfig)
    if not banner or not banner:IsShown()then return end
    local window=restoreConfig
    local layout=restoreLayout
    restoreConfig,restoreLayout=nil,nil
    banner:Hide()
    if openConfig and window then window:Show()end
    if layout then layout(openConfig)end
end
local function use(key)
    if key=='ESCAPE'then stop(true);return end
    if not key or modifierKeys[key] or InCombatLockdown()then return end
    updateTarget()
    if not command then return end
    local bindingSet=GetCurrentBindingSet()
    if target.stormBuffID and key=='DELETE'and not IsShiftKeyDown()and not IsAltKeyDown()and not IsControlKeyDown()then
        clearBuffKeys(bindingSet);return
    end
    local confirm=pending and key==pending.confirm
    local raw=key
    if confirm then
        key=pending.key
    else
        if IsShiftKeyDown()then key='SHIFT-'..key end
        if IsControlKeyDown()then key='CTRL-'..key end
        if IsAltKeyDown()then key='ALT-'..key end
    end
    local previous=GetBindingAction and GetBindingAction(key)
    if confirm and (previous~=pending.previous or bindingSet~=pending.set)then
        pending=nil;banner.message:SetText('Binding changed. Choose the key again.');return
    end
    pending=nil
    if not confirm and previous and previous~='' and previous~='NONE' and previous~=command then
        local accept=raw=='ENTER' and 'SPACE' or 'ENTER'
        pending={key=key,previous=previous,set=bindingSet,confirm=accept}
        local old=_G['BINDING_NAME_'..previous] or previous
        banner.message:SetText(key..' replaces '..old..'. '..accept..' to confirm.')
        banner.message:SetTextColor(1,.75,.26)
        return
    end
    local assigned=(bindingSet==1 or bindingSet==2) and SetBinding(key,command)
    local saved=false
    if assigned then
        local ok,result=pcall(SaveBindings,bindingSet)
        saved=ok and result~=false
        if not saved then
            if previous and previous~='' and previous~='NONE'then SetBinding(key,previous)
            else SetBinding(key)end
        end
    end
    if saved then
        banner.refreshSlots=true
        local name=GetBindingText and GetBindingText(key,'KEY_',1) or key
        banner.message:SetText((name or key)..' bound to '..label)
        banner.message:SetTextColor(.62,.92,.55)
    else
        banner.message:SetText('Could not bind '..key)
        banner.message:SetTextColor(1,.48,.35)
    end
end
local function build()
    banner=CreateFrame('Frame','StormUIQuickBinding',UIParent)
    banner:SetFrameStrata('DIALOG');banner:SetFrameLevel(46)
    banner:SetSize(400,66);banner:SetPoint('TOP',UIParent,'TOP',0,-66)
    C.SetPanelAppearance(banner,'toolbar',.94)
    local title=banner:CreateFontString(nil,'OVERLAY')
    title:SetPoint('TOPLEFT',banner,'TOPLEFT',12,-7);C.Font(title,13,'OUTLINE')
    title:SetText('Bind Mode');title:SetTextColor(1,.84,.5)
    local message=banner:CreateFontString(nil,'OVERLAY')
    message:SetPoint('BOTTOMLEFT',banner,'BOTTOMLEFT',12,9);message:SetWidth(376)
    message:SetJustifyH('LEFT');C.Font(message,10,'OUTLINE');banner.message=message
    local done=CreateFrame('Button',nil,banner,'UIPanelButtonTemplate')
    done:SetSize(48,23);done:SetPoint('TOPRIGHT',banner,'TOPRIGHT',-8,-6);done:SetText('Done')
    done:SetScript('OnClick',function()stop(true)end)
    halo=CreateFrame('Button',nil,UIParent)
    halo:SetFrameStrata('DIALOG');halo:SetFrameLevel(20)
    halo:SetBackdrop({edgeFile=WHITE,edgeSize=2});halo:SetBackdropBorderColor(.9,.73,.35,.9)
    halo:EnableMouse(true);halo:EnableMouseWheel(true);halo:RegisterForClicks('AnyUp')
    halo:SetScript('OnMouseWheel',function(_,delta)if delta~=0 then use(delta>0 and'MOUSEWHEELUP'or'MOUSEWHEELDOWN')end end)
    halo:SetScript('OnClick',function(_,button)
        local number=button=='MiddleButton'and'3'or button and button:match('^Button([45])$')
        if number then use('BUTTON'..number)end
    end)
    halo:Hide()
    banner:SetScript('OnKeyDown',function(_,key)use(key)end)
    banner:SetScript('OnEvent',function(self,event)
        if event=='PLAYER_REGEN_DISABLED'then stop(false)
        else self.refreshSlots=true end
    end)
    local function refreshOpacity()
        local presentation=E.PlayerFrame and E.PlayerFrame.Presentation
        if presentation and presentation.Refresh then presentation.Refresh(true)end
    end
    banner:SetScript('OnShow',refreshOpacity)
    banner:SetScript('OnHide',function(self)
        refreshOpacity()
        pending=nil
        halo:Hide();self:EnableKeyboard(false);self:SetScript('OnUpdate',nil)
        if hiddenPanel then hiddenPanel:Hide()end
        for i=#emptySlots,1,-1 do emptySlots[i]=nil end
        self:UnregisterEvent('PLAYER_REGEN_DISABLED')
        for _,event in ipairs(slotEvents)do self:UnregisterEvent(event)end
        local layout=restoreLayout
        target,command,label,restoreConfig,restoreLayout=nil,nil,nil,nil,nil
        if layout then layout(not self:IsShown() and not InCombatLockdown())end
    end)
    UISpecialFrames=UISpecialFrames or {}
    UISpecialFrames[#UISpecialFrames+1]='StormUIQuickBinding'
    banner:Hide()
end
function I.CanStartQuickBind()
    local rack=E.GearRack
    return not InCombatLockdown() and SetBinding~=nil and (E.ModuleEnabled('actionBars')
        or rack and rack.CanQuickBindTrinkets and rack.CanQuickBindTrinkets()or buffList()~=nil)
end
function I.CancelQuickBind()stop(false)end
function I.StartQuickBind(onClose)
    if not I.CanStartQuickBind()then return false end
    if not banner then build()end
    if banner:IsShown()then return false end
    if I.LockActionMovers then I.LockActionMovers()end
    if I.CloseActionBarEditor then I.CloseActionBarEditor()end
    local window=E.configWindow
    if window and window:IsShown()then restoreConfig=window;window:Hide()end
    restoreLayout=type(onClose)=='function'and onClose or nil
    banner:ClearAllPoints();banner:SetPoint('TOP',UIParent,'TOP',0,restoreLayout and -16 or -66)
    banner.message:SetText(instruction);banner.message:SetTextColor(.88,.91,.94)
    banner:Show()
    refreshHiddenSlots()
    banner:RegisterEvent('PLAYER_REGEN_DISABLED')
    for _,event in ipairs(slotEvents)do banner:RegisterEvent(event)end
    local elapsed,rescan=0,.24
    banner:SetScript('OnUpdate',function(self,dt)
        if rescan then
            rescan=rescan-dt
            if rescan<=0 then self.refreshSlots=true;rescan=nil end
        end
        elapsed=elapsed+dt
        if elapsed<.04 then return end
        elapsed=0
        if self.refreshSlots then self.refreshSlots=nil;refreshHiddenSlots()end
        updateTarget()
    end)
    return true
end
local function bindSettings()
    if not I.CanStartQuickBind()then stop(false)
    elseif banner and banner:IsShown()then banner.refreshSlots=true end
end
I.RegisterSurfaceApply('actionBars',bindSettings)
end

-- Use Blizzard's binding rows and command handlers with a filtered index.
do
local E=EpochModsStormscion
local I,C=E.Interface,E.CPA
if not(I and C)then return end
local frame,search,baseUpdate,filteredUpdate,empty
local nativeKeyboard,drawing
local function enabled()
    return E.ModuleEnabled('actionBars')and C.Get('interface','keybindingSearch',true)~=false
end
local function matches(text,query)
    for word in query:gmatch('%S+')do if not text:find(word,1,true)then return false end end
    return true
end
local function results(query)
    local rows={}
    local group,previous
    for index=1,GetNumBindings()do
        local command,key1,key2=GetBinding(index,frame.mode)
        if command then
            if command:sub(1,6)=='HEADER'then
                group={header=_G['BINDING_'..command]or command}
            else
                local name=GetBindingText(command,'BINDING_NAME_')or command
                local key1Text=key1 and GetBindingText(key1,'KEY_')
                local key2Text=key2 and GetBindingText(key2,'KEY_')
                local label=table.concat({group and group.header or'',name,command,
                    key1Text or'',key2Text or'',key1 or'',key2 or''},' '):lower()
                if matches(label,query)then
                    if group and group~=previous then rows[#rows+1]=group;previous=group end
                    rows[#rows+1]={command=command,label=name,key1=key1Text,key2=key2Text}
                end
            end
        end
    end
    return rows
end
local function placeKey(button,text,command,selected)
    button.commandName=command;button:SetAlpha(text and 1 or .8)
    button:SetText(text or (NORMAL_FONT_COLOR_CODE..NOT_BOUND..FONT_COLOR_CODE_CLOSE))
    button:UnlockHighlight()
    if selected then button:LockHighlight()end
    button:Show()
end
local function paint()
    if drawing then return end
    local query=search:GetText():lower():match('^%s*(.-)%s*$')
    if query==''then empty:Hide();return baseUpdate()end
    local rows=results(query)
    local scroll=KeyBindingFrameScrollFrame
    local displayed,height=KEY_BINDINGS_DISPLAYED or 17,KEY_BINDING_HEIGHT or 20
    drawing=true
    FauxScrollFrame_Update(scroll,#rows,displayed,height)
    local offset=FauxScrollFrame_GetOffset(scroll)
    for index=1,displayed do
        local name='KeyBindingFrameBinding'..index
        local row,entry=_G[name],rows[offset+index]
        if not entry then row:Hide()
        else
            local header,desc,first,second=_G[name..'Header'],_G[name..'Description'],_G[name..'Key1Button'],_G[name..'Key2Button']
            if entry.header then
                header:SetText(entry.header);header:Show();desc:Hide();first:Hide();second:Hide()
            else
                header:Hide();desc:SetText(entry.label);desc:Show()
                local selected=frame.selected==entry.command
                placeKey(first,entry.key1,entry.command,selected and frame.keyID==1)
                placeKey(second,entry.key2,entry.command,selected and frame.keyID~=1)
            end
            row:Show()
        end
    end
    if #rows==0 then empty:Show()else empty:Hide()end
    KeyBindingFrame_UpdateUnbindKey()
    drawing=nil
end
local function stopSearch()
    if not search then return end
    search:ClearFocus();search:Hide();empty:Hide()
    if KeyBindingFrame_Update==filteredUpdate then KeyBindingFrame_Update=baseUpdate end
    if search:GetText()~=''then search:SetText('')end
end
local function startSearch()
    if not enabled() then return end
    if KeyBindingFrame_Update~=filteredUpdate then baseUpdate=KeyBindingFrame_Update;KeyBindingFrame_Update=filteredUpdate end
    search:Show()
end
local function install()
    if frame or not(KeyBindingFrame and KeyBindingFrame_Update and KeyBindingFrameScrollFrame and GetBinding)then return end
    frame=KeyBindingFrame
    search=CreateFrame('EditBox','StormUIKeyBindingSearch',frame,'InputBoxTemplate')
    search:SetSize(152,20);search:SetPoint('TOPLEFT',frame,'TOPLEFT',26,-9)
    search:SetAutoFocus(false);search:SetTextInsets(18,18,0,0)
    search:SetScript('OnEditFocusGained',function()
        KeyBindingFrame_SetSelected(nil);KeyBindingFrameOutputText:SetText('')
        local state=frame.IsKeyboardEnabled and frame:IsKeyboardEnabled()
        nativeKeyboard=not frame.IsKeyboardEnabled or state==true or state==1
        frame:EnableKeyboard(false)
        KeyBindingFrame_Update()
    end)
    search:SetScript('OnEditFocusLost',function()frame:EnableKeyboard(nativeKeyboard)end)
    local glass=search:CreateTexture(nil,'ARTWORK')
    glass:SetTexture([[Interface\Common\UI-Searchbox-Icon]]);glass:SetSize(14,14);glass:SetPoint('LEFT',search,'LEFT',0,0)
    empty=frame:CreateFontString(nil,'OVERLAY','GameFontHighlight')
    empty:SetText('No matching bindings');empty:SetPoint('TOPLEFT',frame,'TOPLEFT',28,-58);empty:Hide()
    filteredUpdate=paint
    E.UISearch.Attach(search,{placeholder='Search bindings',placeholderX=18,onChange=function()
        if KeyBindingFrame_Update~=filteredUpdate then return end
        local scroll=KeyBindingFrameScrollFrame
        local slider=_G[scroll:GetName()..'ScrollBar']
        if slider then slider:SetValue(0)end
        scroll.offset=0
        filteredUpdate()
    end})
    frame:HookScript('OnShow',startSearch)
    frame:HookScript('OnHide',stopSearch)
    search:Hide()
    if frame:IsShown()then startSearch()end
end
local loader=CreateFrame('Frame')
loader:RegisterEvent('ADDON_LOADED');loader:RegisterEvent('PLAYER_LOGIN')
loader:SetScript('OnEvent',function(self,event,name)
    if event=='PLAYER_LOGIN'or name=='Blizzard_BindingUI'then
        install()
        if frame then self:UnregisterEvent('ADDON_LOADED');self:UnregisterEvent('PLAYER_LOGIN')end
    end
end)
local function searchSettings()
    if not frame and enabled()then install()end
    if frame and frame:IsShown()then
        if enabled()then startSearch()else stopSearch();KeyBindingFrame_Update()end
    end
end
I.RegisterSurfaceApply('actionBars',searchSettings)
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='keybinding_search',title='Key bindings',fields={
    {key='keybindingSearch',label='Search Blizzard Key Bindings',type='toggle',default=true,
     tooltip='Filter the native Key Bindings list by command, category or assigned key.'},
}}
end
