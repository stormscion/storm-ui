local E = EpochModsStormscion
local C, A = E.CPA, E.Automation
if not A or not C or not C.schemas or not C.schemas.automation then return end
local section = C.schemas.automation
local catalogue = E.ConsumableCatalogue
local defaultTemplate = [[#showtooltip\n%MACRO%]]
local macros = {
    {name='AutoHP', label='Food', description='Restores health with food.', categories={'conjfood','percfood','food'}},
    {name='AutoMP', label='Drinks', description='Restores mana with water or other drinks.', categories={'conjwater','percwater','water'}},
    {name='AutoPotHP', label='Health Potion', description='Uses a health potion, healthstone, or Shift-bandage.', categories={'hppot','hstone','bandage'}},
    {name='AutoPotMP', label='Mana Potion', description='Uses a mana potion or mana gem. Drinks use the separate AutoMP macro.', categories={'mppot','mstone'}},
}
local legacyMethods = {'Scan', 'Edit', 'ALT_CLICK_ITEM'}
local driver = CreateFrame('Frame')
local status = 'Macro management is off.'
local comparison = {}
local lookup, excluded, excludedText, legacy, originalMethods
local pending, active, hooked
local function pauseLegacy() end

local function setting(key, fallback)
    return C.Get('automation', 'consumables.'..key, fallback)
end

local function itemLookup()
    if lookup then return lookup end
    lookup = {}
    for category, scores in pairs(catalogue) do
        for id, score in scores:gmatch('(%d+):(%d+)') do
            id = tonumber(id)
            lookup[id] = lookup[id] or {}
            lookup[id][category] = tonumber(score)
        end
    end
    return lookup
end

local function exclusions()
    local value = tostring(setting('excluded', ''))
    if value ~= excludedText then
        excluded, excludedText = {}, value
        for id in value:gmatch('%d+') do excluded[tonumber(id)] = true end
    end
    return excluded
end

local function selectItems()
    local best, waiting, waitingCategories = {}, {}, {}
    local items, ignored = itemLookup(), exclusions()
    local level = UnitLevel('player')
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            local link = GetContainerItemLink(bag, slot)
            local id = link and tonumber(link:match('item:(%d+)')) or GetContainerItemID and GetContainerItemID(bag, slot)
            local scores = id and items[id]
            if scores and not ignored[id] then
                local name, _, _, _, requiredLevel = GetItemInfo(link or id)
                if not name then
                    waiting[id] = true
                    for category in pairs(scores) do waitingCategories[category] = true end
                elseif (requiredLevel or 0) <= level then
                    local stack = select(2, GetContainerItemInfo(bag, slot)) or 1
                    for category, score in pairs(scores) do
                        local current = best[category]
                        if not current or score > current.score or score == current.score and stack < current.stack then
                            best[category] = {id = id, score = score, stack = stack}
                        end
                    end
                end
            end
        end
    end
    local function id(category) return best[category] and best[category].id end
    return {
        {item = id('conjfood') or id('percfood') or id('food')},
        {item = id('conjwater') or id('percwater') or id('water')},
        {pot = id('hppot'), stone = id('hstone'), bandage = id('bandage')},
        {pot = id('mppot'), stone = id('mstone')},
    }, waiting, waitingCategories
end

local function useCommands(choice)
    if choice.item then return '/use item:'..choice.item end
    local pot, stone, bandage = choice.pot, choice.stone, choice.bandage
    local shift = bandage and '[mod:shift,target=player] item:'..bandage
    if not (pot or stone) then return shift and '/use '..shift or '' end
    local use = shift and '/use '..shift..'; ' or '/use '
    if stone and pot then
        local reset = stone == 22044 and '120/combat' or 'combat'
        return use..'[nocombat] item:'..stone..
            '\n/castsequence [combat,nomod] reset='..reset..' item:'..stone..', item:'..pot
    end
    local recovery = 'item:'..(stone or pot)
    return use..'[combat] '..recovery..'; '..recovery
end

local function templateBody(template, choice)
    if type(template) ~= 'string' or not template:find('%MACRO%', 1, true) then
        return nil, 'Include %MACRO% in the template.'
    end
    local commands = useCommands(choice)
    local body = template:gsub('\\n', '\n'):gsub('%%MACRO%%', function() return commands end)
    body = body:gsub('%s+$', '')
    if #body > 255 then return nil, 'Expanded macro exceeds 255 bytes.' end
    return body ~= '' and body or '#showtooltip'
end

local function accountMacro(name)
    for index = 1, GetNumMacros() do
        local found, _, body = GetMacroInfo(index)
        if found == name then return index, body end
    end
end

local function describe(body)
    local names, seen = {}, {}
    for id in (body or ''):gmatch('item:(%d+)') do
        if not seen[id] then
            names[#names+1] = GetItemInfo(tonumber(id)) or 'item:'..id
            seen[id] = true
        end
    end
    return #names > 0 and table.concat(names, ', ') or 'No managed item'
end

local function templateFor(index)
    return setting(index % 2 == 1 and 'healthTemplate' or 'manaTemplate', defaultTemplate)
end

local function scan(write)
    local choices, waiting, waitingCategories = selectItems()
    local pendingItems = next(waiting) ~= nil
    local waitingMacros = {}
    local issue
    for index, macro in ipairs(macros) do
        local slot, current = accountMacro(macro.name)
        local choice = choices[index]
        for _, category in ipairs(macro.categories) do
            if waitingCategories[category] then waitingMacros[index] = true; break end
        end
        local body, err = templateBody(templateFor(index), choice)
        issue = issue or err
        -- An uncached item can improve this choice later. A usable fallback
        -- should replace the empty or depleted macro in the meantime.
        if write and slot and body and body ~= current and (not waitingMacros[index] or next(choice)) then
            EditMacro(slot, nil, nil, body)
            current = body
        end
        comparison[index] = 'Current  '..(slot and describe(current) or 'Macro missing')..
            '\nSelected  '..(err or describe(body))
    end
    if active then
        pending = pendingItems and waiting or nil
        if pending then driver:RegisterEvent('GET_ITEM_INFO_RECEIVED')
        else driver:UnregisterEvent('GET_ITEM_INFO_RECEIVED') end
    end
    if not active then
        status = pendingItems and 'Comparison only. Some item data is still loading.' or 'Comparison only. Macro management is off.'
    elseif pendingItems then status = 'Using available consumables while item data loads.'
    elseif issue then status = issue
    elseif InCombatLockdown() then status = 'Updates resume after combat.'
    else status = 'Managing the four Auto macros.' end
    return choices, waitingMacros
end

local function releaseLegacy()
    if not legacy then return end
    local owner = legacy
    for _, method in ipairs(legacyMethods) do
        if owner[method] == pauseLegacy then owner[method] = originalMethods[method] end
    end
    legacy, originalMethods = nil, nil
    if owner.db and not InCombatLockdown() and type(owner.Scan) == 'function' then owner:Scan() end
end

local function claimLegacy()
    local owner = _G.Buffet
    if not owner then return not (IsAddOnLoaded and IsAddOnLoaded('Buffet')) end
    if owner == legacy then return true end
    if not GetAddOnMetadata or GetAddOnMetadata('Buffet', 'Version') ~= '3.3.5' then return false end
    for _, method in ipairs(legacyMethods) do
        if type(owner[method]) ~= 'function' then return false end
    end
    originalMethods, legacy = {}, owner
    for _, method in ipairs(legacyMethods) do
        originalMethods[method], owner[method] = owner[method], pauseLegacy
    end
    return true
end

local elapsed = 0
local function update(self, delta)
    elapsed = elapsed + delta
    if elapsed < .12 then return end
    self:SetScript('OnUpdate', nil)
    if InCombatLockdown() then status = 'Updates resume after combat.'
    elseif claimLegacy() then scan(true)
    else status = 'Disable the other Buffet version before managing macros.' end
end

local function schedule()
    if not active then return end
    if InCombatLockdown() then status = 'Updates resume after combat.'; return end
    elapsed = 0
    driver:SetScript('OnUpdate', update)
end

driver:SetScript('OnEvent', function(self, event, id)
    if event == 'PLAYER_LOGIN' then
        self:UnregisterEvent('PLAYER_LOGIN')
        -- Saved macro management must resume after every login or /reload.
        A.ApplySettings()
    elseif event == 'ADDON_LOADED' then
        if type(id) == 'string' and id:lower() == 'buffet' then schedule() end
    elseif event == 'BAG_UPDATE' then
        if id == nil or type(id) == 'number' and id >= 0 and id <= (NUM_BAG_SLOTS or 4) then schedule() end
    elseif event == 'GET_ITEM_INFO_RECEIVED' then
        if pending and pending[id] then schedule() end
    else schedule() end
end)

local function toggleExclusion(button, mouseButton)
    if not active or mouseButton ~= 'LeftButton' or not IsAltKeyDown() then return end
    if _G.Buffet and legacy ~= _G.Buffet then return end
    local bag = button:GetParent():GetID()
    if not bag or bag < 0 or bag > (NUM_BAG_SLOTS or 4) then return end
    local link = GetContainerItemLink(bag, button:GetID())
    local id = link and tonumber(link:match('item:(%d+)'))
    if not id or not itemLookup()[id] then return end
    local ignored, ids = exclusions(), {}
    ignored[id] = not ignored[id] or nil
    for item in pairs(ignored) do ids[#ids+1] = item end
    table.sort(ids)
    C.Set('automation', 'consumables.excluded', table.concat(ids, ', '))
    E.Print((GetItemInfo(link) or 'item:'..id)..(ignored[id] and ' excluded from consumable macros.' or ' included in consumable macros.'))
    schedule()
end

local applyRestocking = A.ApplySettings
function A.ApplySettings()
    applyRestocking()
    local enabled = setting('enabled', false)
    if enabled and not active then
        active = true
        status = 'Checking carried consumables.'
        driver:RegisterEvent('BAG_UPDATE')
        driver:RegisterEvent('PLAYER_ENTERING_WORLD')
        driver:RegisterEvent('PLAYER_LEVEL_UP')
        driver:RegisterEvent('PLAYER_REGEN_ENABLED')
        driver:RegisterEvent('ADDON_LOADED')
        if not hooked and type(ContainerFrameItemButton_OnModifiedClick) == 'function' then
            hooksecurefunc('ContainerFrameItemButton_OnModifiedClick', toggleExclusion)
            hooked = true
        end
    elseif not enabled and active then
        active, pending = nil, nil
        driver:UnregisterAllEvents()
        driver:SetScript('OnUpdate', nil)
        releaseLegacy()
        status = 'Macro management is off.'
    end
    schedule()
end

function A.CompareConsumables()
    scan(false)
end

local function place(index)
    if InCombatLockdown() then E.Print('Place consumable macros after combat.'); return end
    if not active or not claimLegacy() then E.Print('Enable consumable macro management first.'); return end
    local name = macros[index].name
    local slot = accountMacro(name)
    local choices, waiting = scan(true)
    if waiting[index] and not next(choices[index]) then E.Print('Wait for item data before placing the macro.'); return end
    local body, err = templateBody(templateFor(index), choices[index])
    if not body then E.Print(err); return end
    if not slot then
        if GetNumMacros() >= (MAX_ACCOUNT_MACROS or 36) then E.Print('The account macro pool is full.'); return end
        slot = CreateMacro(name, 1, body, nil)
        if not slot or slot == 0 then E.Print('Could not create '..name..'.'); return end
        scan(false)
    end
    PickupMacro(slot)
end

local function validateExclusions(value)
    if value:find('[^%d,%s]') then return nil, 'Enter numeric item IDs separated by commas.' end
    return value
end

local function validateTemplate(value)
    local _, err = templateBody(value, {})
    if err then return nil, err end
    return value
end

local fields = {
    {key='consumables.enabled', type='toggle', label='Manage the four Auto macros', default=false,
        tooltip='Updates existing account macros for food, drink, health and mana recovery. Suspends Buffet 3.3.5 while enabled. Turn it off to give control back.'},
    {type='action', label='Compare current and selected items', method='CompareConsumables',
        tooltip='Check the available consumables and compare them with your existing macros.'},
    {type='readout', label='Macro management', readout=function() return status end},
    {key='consumables.excluded', type='text', label='Excluded item IDs', default='', validate=validateExclusions,
        tooltip='Separate item IDs with commas. You can also Alt-click a carried consumable to add or remove it while managing macros.'},
    {key='consumables.healthTemplate', type='text', label='Health macro', inlineLabel=true, default=defaultTemplate, validate=validateTemplate,
        tooltip=[[Used by AutoHP and AutoPotHP. %MACRO% inserts the consumable commands. Type \n for a new line.]]},
    {key='consumables.manaTemplate', type='text', label='Mana macro', inlineLabel=true, default=defaultTemplate, validate=validateTemplate,
        tooltip=[[Used by AutoMP and AutoPotMP. %MACRO% inserts the consumable commands. Type \n for a new line.]]},
}
for index, macro in ipairs(macros) do
    local number = index
    local method = 'Place'..macro.name
    A[method] = function() place(number) end
    fields[#fields+1] = {type='readout', label=macro.label..' ('..macro.name..')', readoutHeight=38,
        readout=function() return comparison[number] or 'Compare to see selected consumables.' end}
    fields[#fields+1] = {type='action', label='Place '..macro.label, method=method,
        tooltip=macro.description..' Updates and picks up the account macro for an action bar. Creates it if missing and a slot is available.'}
end
section.sections[#section.sections+1] = {id='consumableMacros', title='Consumable macros',
    icon='INV_Potion_54', columns=2, collapsible=true, fields=fields}
if E.Profiles then
    E.Profiles.RegisterDefaults('automation', {consumables={enabled=false, excluded='',
        healthTemplate=defaultTemplate, manaTemplate=defaultTemplate}})
end
driver:RegisterEvent('PLAYER_LOGIN')
