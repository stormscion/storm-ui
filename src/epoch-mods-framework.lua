-- General enhancement host. Modules must not depend on one another's providers.
EpochModsStormscion = {version='6.3.1'}
local E=EpochModsStormscion
-- BUNDLED_DEFAULT_PROFILE
EpochModsStormscionDB=EpochModsStormscionDB or {}
local function copy(value)
    if type(value)~='table' then return value end
    local result={};for k,v in pairs(value)do result[k]=copy(v)end;return result
end
local function missing(target,defaults)
    for key,value in pairs(defaults or {})do
        if target[key]==nil then target[key]=copy(value)
        elseif type(target[key])=='table'and type(value)=='table'then missing(target[key],value)end
    end
    return target
end
local baselineApplied=setmetatable({},{__mode='k'})
local retiredPlayerSettings={'priestRenew','priestSpiritTap','playerTimerBetaOffV1'}
local cleanedReportDB
local function database()
    -- WoW loads SavedVariables AFTER executing addon files. Never retain an
    -- early local reference: it becomes a detached, unsaved settings table.
    EpochModsStormscionDB=EpochModsStormscionDB or {}
    local db=EpochModsStormscionDB
    -- Step 1's report is archived in the migration workspace. Retire only its
    -- diagnostic payload from the actual loaded SavedVariables table.
    if cleanedReportDB~=db then db.perfStep1=nil;cleanedReportDB=db end
    db.characters=db.characters or {}
    return db
end
function E.UpgradeCombatTextSettings(settings)
    if not settings then return end
    settings.suspendMSBT=nil
    if settings.allPowerGains==true then
        for _,key in ipairs({'powerManaNatural','powerEnergyNatural','powerRageNatural'})do
            if settings[key]==nil then settings[key]=true end
        end
    end
    settings.allPowerGains=nil
    local legacy=settings.replaceNativeOutgoing
    if legacy==nil then return end
    if settings.suppressNativeDamage==nil then settings.suppressNativeDamage=legacy end
    if settings.suppressNativeHealing==nil then settings.suppressNativeHealing=legacy end
    settings.replaceNativeOutgoing=nil
end
local function selectDefaults(profile,module)
    if not profile then return {} end
    if module then return {[module]=profile[module]} end
    return profile
end
function E.DefaultProfile(module)
    -- A module reset should never copy unrelated presets, spell lists or layouts.
    local profile=copy(selectDefaults(database().defaultProfile,module))
    E.UpgradeCombatTextSettings(profile.combatText)
    missing(profile,selectDefaults(E.bundledDefaults,module))
    if profile.interface then profile.interface.minimapTray=nil end
    if module then return profile[module]end
    return profile
end
-- SETUP_POLICY
function E.Settings(module)
    local db=database()
    local name=UnitName('player')
    local realm=GetRealmName()
    -- Keep early settings lookups separate from the real character.
    local key=(name or '?')..' - '..(realm or '?')
    db.characters[key]=db.characters[key] or {}
    local c=db.characters[key]
    if E.InitializeSetupProfile and name and realm then E.InitializeSetupProfile(c)end
    if E.ResolveProfileSettings then c=E.ResolveProfileSettings(db,key,c)end
    -- Fill missing keys once per live settings table. Existing preferences,
    -- including false/zero and manually changed nested values, always win.
    c[module]=c[module] or {}
    if not baselineApplied[c[module]]then
        if module=='combatText'then E.UpgradeCombatTextSettings(c[module])end
        missing(c[module],E.ProfileDefaults and E.ProfileDefaults(c,module)or E.DefaultProfile(module))
        if module=='interface' then
            c[module].minimapTray=nil
        elseif module=='playerframe' then
            local defaults=db.defaultProfile and db.defaultProfile.playerframe
            for _,key in ipairs(retiredPlayerSettings)do
                c[module][key]=nil
                if defaults then defaults[key]=nil end
            end
        end
        baselineApplied[c[module]]=true
    end
    return c[module]
end
local interfaceModules={actionBars=true,minimapControls=true,tooltips=true,dungeonLoot=true}
function E.MigrateInterfaceModule(module,settings,legacy)
    if not interfaceModules[module] or settings.enabled~=nil then return end
    if module=='dungeonLoot' then
        settings.enabled=legacy.enabled~=false and legacy.dungeonLoot==true
    else
        settings.enabled=legacy.enabled~=false
    end
end
function E.SaveDefaults()
    if E.Profiles and E.Profiles.draft then E.Print('Finish or cancel setup before saving account defaults.');return false end
    local db=database();local profile={}
    for _,module in ipairs({'nameplates','playerframe','auras','resources','bags','gameplay','chat','interface','alerts','cooldowns','displays','automation','combatText','combatMeter','nearby','itemrack','auctions','rings','questing','groupFrames','spellRules','healing','actionBars','minimapControls','tooltips','dungeonLoot','conditionalColors','stormbar'})do
        local enabled=E.ModuleEnabled(module)
        local settings=E.Settings(module);local snapshot=copy(settings)
        local schema=E.CPA and E.CPA.schemas and E.CPA.schemas[module]
        for _,section in ipairs(schema and schema.sections or {})do
            for _,field in ipairs(section.fields or {})do if field.key and field.default~=nil and (not field.module or field.module==module)then
                local target=snapshot;local keys={}
                for key in field.key:gmatch('[^.]+')do keys[#keys+1]=key end
                for i=1,#keys-1 do target[keys[i]]=target[keys[i]]or {};target=target[keys[i]]end
                if target[keys[#keys]]==nil then target[keys[#keys]]=copy(field.default)end
            end end
        end
        if snapshot.enabled==nil then snapshot.enabled=enabled end
        profile[module]=snapshot
    end
    db.previousDefaultProfile=copy(db.defaultProfile)
    db.defaultProfile=profile
    db.defaultProfileSource=(UnitName('player')or '?')..' - '..(GetRealmName()or '?')
    E.Print('Current settings saved as defaults. Existing character settings are preserved; /reload saves the snapshot to disk.')
    return profile
end
function E.ModuleEnabled(module)
    local settings=E.Settings(module)
    if interfaceModules[module] and settings.enabled==nil then E.MigrateInterfaceModule(module,settings,E.Settings('interface'))end
    local enabled=settings.enabled
    if module=='stormbar'or module=='nearby'or module=='combatText'or module=='combatMeter'or module=='itemrack'or module=='auctions'or module=='rings'or module=='questing'or module=='groupFrames'or module=='dungeonLoot'then return enabled==true end
    return enabled~=false
end
function E.FeatureEnabled(module,feature)
    local s=E.Settings(module)
    return s.enabled~=false and (not s.features or s.features[feature]~=false)
end
function E.Print(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('Storm UI: '..message) else print('Storm UI: '..message) end
end
function E.Status()
    local state={}
    local exports={nameplates='Nameplates',playerframe='PlayerFrame',auras='PlayerAuras',resources='Resources',bags='Bags',gameplay='Gameplay',chat='Chat'}
    for _,id in ipairs({'nameplates','playerframe','auras','resources','bags','gameplay','chat'})do
        local module=E[exports[id]]
        local status=not E.ModuleEnabled(id)and 'off'or not module and 'NOT LOADED (restart)'or module.error and ('error: '..module.error)or 'loaded'
        state[#state+1]=id..'='..status
    end
    E.Print(E.version..' | '..table.concat(state,', '))
end
-- One delayed sample lets the user move off the chat input. Never read
-- edit box contents or change the frame under investigation.
local mouseProbe
local function inspectMouse()
    mouseProbe=mouseProbe or CreateFrame('Frame')
    local timer=mouseProbe
    timer:Show()
    local remaining=3
    E.Print('Hover the affected control. Checking mouse focus in 3 seconds.')
    timer:SetScript('OnUpdate',function(self,elapsed)
        remaining=remaining-elapsed
        if remaining>0 then return end
        self:SetScript('OnUpdate',nil);self:Hide()
        local frame=GetMouseFocus()
        if not frame then E.Print('No mouse focus.');return end
        for i=1,6 do
            local name=frame:GetName()or frame:GetObjectType()
            local disabled=frame.IsEnabled and not frame:IsEnabled()
            E.Print(('%s%s [%s %d, %.0f%%]%s'):format(i==1 and 'Mouse over 'or 'Parent ',name,
                frame:GetFrameStrata(),frame:GetFrameLevel(),frame:GetEffectiveAlpha()*100,disabled and ' disabled'or ''))
            frame=frame:GetParent()
            if not frame or frame==UIParent then break end
        end
    end)
end
SLASH_EPOCHMODSSTORMSCION1='/sui'
SLASH_EPOCHMODSSTORMSCION2='/epochmods'
SLASH_EPOCHMODSSTORMSCION3='/cpa'
SlashCmdList.EPOCHMODSSTORMSCION=function(message)
    message=(message or ''):lower():match('^%s*(.-)%s*$')
    if message=='status' then E.Status()
    elseif message=='hit' then inspectMouse()
    elseif (message=='bar'or message=='stormbar')and E.StormBar then E.StormBar.OpenSettings()
    elseif message=='savedefaults' then E.SaveDefaults()
    elseif E.ConfigSearch and E.ConfigSearch.Open and
        (message=='favorites'or message=='recent'or message=='find'or message:match('^find%s'))then
        E.ConfigSearch.Open((message=='favorites'or message=='recent')and message or message:sub(5):match('^%s*(.*)'))
    elseif message=='sample'and E.Diagnostics then
        if E.Diagnostics.sampling then
            E.Diagnostics.StopSampling()
            E.Print('Sampling stopped. Use /sui diagnostics to read the report.')
        else
            E.Diagnostics.StartSampling()
            E.Print('Sampling for 3 minutes. Use /sui sample to stop or /sui diagnostics to view results.')
        end
    elseif message=='diagnostics'and E.OpenDiagnostics then E.OpenConfig();E.OpenDiagnostics()
    elseif message=='setup'and E.OpenSetup then E.OpenSetup()
    elseif E.OpenConfig then E.OpenConfig()
    else E.Status() end
end
