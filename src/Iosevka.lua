-- Bundled shared-font bridge. Keep historical media names, not the old addon.
local BUNDLED=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local FONT=BUNDLED
local NAME='Iosevka'
local retiredWeights={regular=true,medium=true,bold=true,italic=true,semibolditalic=true}
local function trimFonts(fonts)
    local removed={}
    for name,path in pairs(fonts or{})do
        local weight=type(path)=='string'and path:lower():gsub('/','\\'):match('interface\\addons\\iosevka\\iosevkaterm%-(%a+)%.ttf$')
        if retiredWeights[weight]then fonts[name]=nil;removed[name]=true
        elseif weight=='semibold'then fonts[name]=BUNDLED end
    end
    return removed
end
local function sharedFont(lib,name,path)
    local fonts=lib.MediaTable and lib.MediaTable.font
    -- LSM ignores duplicate names. Our early load-time alias can precede the
    -- real saved choice; replace only our known aliases and notify consumers.
    if fonts and fonts[name]and fonts[name]~=path then
        fonts[name]=path
        if lib.callbacks and lib.callbacks.Fire then lib.callbacks:Fire('LibSharedMedia_Registered','font',name)end
    else lib:Register('font',name,path,255)end
end
local function Register()
    local host=EpochModsStormscion
    local choice=host and host.GetUIFont and host.GetUIFont()
    if choice then FONT=choice.path;NAME=choice.id=='semibold'and'Iosevka'or choice.label end
    local lib=LibStub and LibStub:GetLibrary('LibSharedMedia-3.0',true)
    if lib and lib.MediaTable then
        local removed=trimFonts(lib.MediaTable.font)
        local list=lib.List and lib:List('font')
        if list then for i=#list,1,-1 do if removed[list[i]]then table.remove(list,i)end end end
    end
    if lib then
        for _,entry in ipairs(host and host.fontChoices or{})do sharedFont(lib,entry.label,entry.path)end
        sharedFont(lib,NAME,FONT)
        sharedFont(lib,'Iosevka',FONT)
        sharedFont(lib,'Iosevka Term SemiBold',BUNDLED)
        -- Old LSM's SetDefault refuses an already-populated default. This
        -- documented registry field is shared by the installed LSM versions.
        if lib.DefaultMedia then lib.DefaultMedia.font=NAME end
    end
end
local function SetFace(object)
    if type(object.GetFont)~='function' or type(object.SetFont)~='function' then return end
    local path,size,flags=object:GetFont()
    if path~=FONT and type(size)=='number' and size>0 then
        object:SetFont(FONT,size,flags or '')
    end
end
local function ApplyFont(object)
    local kind=type(object)
    if kind=='table' or kind=='userdata' then pcall(SetFace,object) end
end
local function StandardFonts()
    STANDARD_TEXT_FONT=FONT
    UNIT_NAME_FONT=FONT
    DAMAGE_TEXT_FONT=FONT
    NAMEPLATE_FONT=FONT
    local seen={}
    for _,object in pairs(_G) do
        local kind=type(object)
        if (kind=='table' or kind=='userdata') and not seen[object] then
            seen[object]=true
            pcall(SetFace,object)
        end
    end
end
local function ApplyChatFont(chatFrame)
    if chatFrame then
        ApplyFont(chatFrame)
        local editBox=chatFrame.editBox
        if editBox then
            ApplyFont(editBox)
            ApplyFont(editBox.header)
        end
    end
end
local function ApplyChatFonts()
    ApplyFont(ChatFontNormal)
    ApplyFont(ChatFontSmall)
    ApplyChatFont(DEFAULT_CHAT_FRAME)
    ApplyChatFont(GMChatFrame)
    for _,name in pairs(CHAT_FRAMES or {}) do ApplyChatFont(_G[name]) end
end
local function HookChatFonts()
    if not hooksecurefunc then return end
    -- Run after FrameXML restores the window size or copies it to another tab.
    if type(ChatFrame_ConfigEventHandler)=='function' then
        hooksecurefunc('ChatFrame_ConfigEventHandler',function(chatFrame,event)
            if event=='UPDATE_CHAT_WINDOWS' then ApplyChatFont(chatFrame) end
        end)
    end
    if type(FCF_SetChatWindowFontSize)=='function' then
        hooksecurefunc('FCF_SetChatWindowFontSize',function(_,chatFrame)
            chatFrame=chatFrame or (FCF_GetCurrentChatFrame and FCF_GetCurrentChatFrame())
            ApplyChatFont(chatFrame)
            if chatFrame==DEFAULT_CHAT_FRAME then ApplyChatFont(GMChatFrame) end
        end)
    end
    for _,name in ipairs({'FCF_OpenNewWindow','FCF_OpenTemporaryWindow'}) do
        if type(_G[name])=='function' then
            hooksecurefunc(name,ApplyChatFonts)
        end
    end
end
local function AuraFonts()
    if not WeakAurasSaved or not WeakAuras then return true end
    if WeakAuras.IsLoginFinished and not WeakAuras.IsLoginFinished()then return false end
    local function update(t)
        local changed=false
        for key,value in pairs(t) do
            if type(value)=='table' then changed=update(value) or changed
            elseif (key=='font' or key=='textFont') and type(value)=='string' and value~=NAME then
                t[key]=NAME; changed=true
            end
        end
        return changed
    end
    for _,data in pairs(WeakAurasSaved.displays or {}) do
        if update(data) and WeakAuras.Add then
            local ok,err=pcall(WeakAuras.Add,data,true)
            if not ok then print('Iosevka: aura refresh deferred: '..tostring(err)) end
        end
    end
    return true
end
local loggedIn=false
local frame=CreateFrame('Frame')
frame:RegisterEvent('PLAYER_LOGIN')
frame:RegisterEvent('PLAYER_ENTERING_WORLD')
frame:RegisterEvent('ADDON_LOADED')
frame:SetScript('OnEvent',function(_,event,addon)
    if event=='PLAYER_ENTERING_WORLD' then
        ApplyChatFonts()
        return
    end
    Register()
    if event=='PLAYER_LOGIN' then
        loggedIn=true
        HookChatFonts()
        StandardFonts()
        ApplyChatFonts()
        if AuraFonts()==false then
            local elapsed=0
            frame:SetScript('OnUpdate',function(self,dt)
                elapsed=elapsed+dt;if elapsed<.25 then return end;elapsed=0
                if AuraFonts()then self:SetScript('OnUpdate',nil)end
            end)
        end
    elseif loggedIn then
        StandardFonts()
        ApplyChatFonts()
    elseif addon=='EpochModsStormscion' then
        ApplyChatFonts()
    end
end)
Register()
