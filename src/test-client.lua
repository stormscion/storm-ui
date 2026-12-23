local function loadClient(env)
    local addon = {}
    env.type, env.tonumber = type, tonumber
    setfenv(assert(loadfile('epoch-mods-client.lua')), env)(nil, addon)
    return addon.Client
end

local link = '|cff0070dd|Hitem:42:0:0|h[Item]|h|r'
local function baseline()
    return '3.3.5', '12340', nil, 30300
end

local legacyAPI = {
    GetBuildInfo = baseline,
    GetAddOnMetadata = function(addon, field) return addon .. ':' .. field end,
    GetContainerNumSlots = function(bag) assert(bag == 0); return 16 end,
    GetContainerItemInfo = function(bag, slot)
        assert(bag == 0)
        if slot == 1 then return 'texture', 3 end
    end,
    GetContainerItemLink = function(bag, slot) assert(bag == 0); if slot == 1 then return link end end,
    GetItemInfo = function(item)
        if item == 42 then return 'Item', link, 3, 10 end
    end,
    GetSpellInfo = function(spell)
        if spell == 7 then return 'Spell', 'Rank 1', 'legacy-icon', 1000 end
    end,
}
local legacy = loadClient(legacyAPI)
assert(legacy.kind == 'legacy' and legacy.interface == 30300)
for query, family in pairs(legacy.capabilities) do
    assert(family == 'legacy' and type(legacy[query]) == 'function')
end
assert(legacy.GetAddOnMetadata('Example', 'Version') == 'Example:Version')
assert(legacy.GetContainerNumSlots(0) == 16)
local id, hyperlink, count = legacy.GetContainerItem(0, 1)
assert(id == 42 and hyperlink == link and count == 3 and not legacy.GetContainerItem(0, 2))
local name, itemLink, quality, extra = legacy.GetItemInfo(42)
assert(name == 'Item' and itemLink == link and quality == 3 and extra == nil and not legacy.GetItemInfo(99))
local spell, rank, icon, castTime = legacy.GetSpellInfo(7)
assert(spell == 'Spell' and rank == 'Rank 1' and icon == 'legacy-icon' and castTime == 1000)
assert(not legacy.GetSpellInfo(8))
assert(legacy.GetItemIDFromLink('item:42') == 42 and legacy.GetItemIDFromLink('item:42:0') == 42)
assert(legacy.GetItemIDFromLink('|Hitem:42|h[Item]|h') == 42)
assert(not legacy.GetItemIDFromLink('spell:42') and not legacy.GetItemIDFromLink(42))

local modernAPI = {
    GetBuildInfo = function() return '1.15.10', '56789', nil, 11510 end,
    WOW_PROJECT_CLASSIC = 2,
    WOW_PROJECT_ID = 2,
    C_AddOns = { GetAddOnMetadata = function() return 'modern metadata' end },
    C_Container = {
        GetContainerNumSlots = function() return 24 end,
        GetContainerItemInfo = function(bag, slot)
            assert(bag == 0)
            if slot == 1 then return { itemID = 42, hyperlink = link, stackCount = 4 } end
            if slot == 2 then return { hyperlink = link, stackCount = 2 } end
        end,
    },
    C_Item = { GetItemInfo = function() return 'Modern item', link, 2 end },
    C_Spell = { GetSpellInfo = function(spellID)
        if spellID == 7 then return { name = 'Modern spell', iconID = 123 } end
        if spellID == 9 then return {} end
    end },
}
local modern = loadClient(modernAPI)
assert(modern.kind == 'unknown' and modern.interface == 11510)
for query, family in pairs(modern.capabilities) do
    assert(family == 'modern' and type(modern[query]) == 'function')
end
assert(modern.GetAddOnMetadata('Example', 'Version') == 'modern metadata')
assert(modern.GetContainerNumSlots(0) == 24)
id, hyperlink, count = modern.GetContainerItem(0, 1)
assert(id == 42 and hyperlink == link and count == 4)
id, hyperlink, count = modern.GetContainerItem(0, 2)
assert(id == 42 and hyperlink == link and count == 2 and not modern.GetContainerItem(0, 3))
local partial=loadClient({GetContainerItemInfo=function()return 'texture',1,true end,
    GetContainerItemLink=function()end})
local pendingID,_,_,locked,present=partial.GetContainerItem(0,1)
assert(not pendingID and locked and present)
local pending=loadClient({C_Container={GetContainerItemInfo=function()return {isLocked=true}end}})
assert(select(5,pending.GetContainerItem(0,1)))
assert(not select(5,modern.GetContainerItem(0,3)))

-- Feasibility probes only. Keep mock client APIs out of the shipped UI.
local function freeSlots(client)
    if not client.GetContainerNumSlots or not client.GetContainerItem then return end
    local count = client.GetContainerNumSlots(0)
    if not count or count <= 0 then return end
    local free = 0
    for slot = 1, count do
        local _, _, _, _, occupied = client.GetContainerItem(0, slot)
        if not occupied then free = free + 1 end
    end
    return free
end
local function questAt(api, index)
    if api.C_QuestLog and api.C_QuestLog.GetInfo then
        local info = api.C_QuestLog.GetInfo(index)
        if info and not info.isHeader then return info.questID, info.title end
    elseif api.GetQuestLogTitle then
        local title, _, _, _, header, _, _, _, id = api.GetQuestLogTitle(index)
        if not header and id and id > 0 then return id, title end
    end
end
assert(freeSlots(legacy) == 15 and freeSlots(modern) == 22 and freeSlots(partial) == nil)
local log = { GetQuestLogTitle = function(i)
    return 'Example', 40, nil, nil, i == 1, false, false, false, 123
end }
local classic = { C_QuestLog = { GetInfo = function(i)
    return { title = 'Example', questID = 123, isHeader = i == 1 }
end } }
for _, api in ipairs({log, classic}) do
    local found, title = questAt(api, 2)
    assert(found == 123 and title == 'Example' and not questAt(api, 1))
end
assert(not questAt({}, 1))
EpochModsStormscion={Client=modern}
dofile('epoch-mods-diagnostics.lua')
local report=EpochModsStormscion.Diagnostics.Report()
assert(report:find('Bag items modern',1,true) and report:find('Spell lookup modern',1,true))
name, itemLink, quality = modern.GetItemInfo(42)
assert(name == 'Modern item' and itemLink == link and quality == 2)
spell, rank, icon = modern.GetSpellInfo(7)
assert(spell == 'Modern spell' and rank == nil and icon == 123)
assert(not modern.GetSpellInfo(8) and not modern.GetSpellInfo(9))

local mixed = loadClient({
    GetBuildInfo = baseline,
    GetSpellInfo = legacyAPI.GetSpellInfo,
    C_Spell = modernAPI.C_Spell,
    C_AddOns = modernAPI.C_AddOns,
    GetContainerNumSlots = legacyAPI.GetContainerNumSlots,
    GetContainerItemInfo = legacyAPI.GetContainerItemInfo,
    C_Container = true,
    C_Item = { GetItemInfo = true },
})
assert(mixed.kind == 'legacy' and mixed.GetSpellInfo(7) == 'Spell')
assert(mixed.capabilities.GetSpellInfo == 'legacy')
assert(mixed.capabilities.GetAddOnMetadata == 'modern' and mixed.GetAddOnMetadata() == 'modern metadata')
assert(mixed.capabilities.GetContainerNumSlots == 'legacy' and mixed.GetContainerNumSlots(0) == 16)
assert(mixed.capabilities.GetContainerItem == false and mixed.GetContainerItem == nil)
assert(mixed.capabilities.GetItemInfo == false and mixed.GetItemInfo == nil)

local unversioned = loadClient({ GetItemInfo = legacyAPI.GetItemInfo, C_Spell = modernAPI.C_Spell })
assert(unversioned.kind == 'unknown' and unversioned.interface == nil)
assert(unversioned.capabilities.GetItemInfo == 'legacy' and unversioned.GetItemInfo(42) == 'Item')
assert(unversioned.capabilities.GetSpellInfo == 'modern' and unversioned.GetSpellInfo(7) == 'Modern spell')

local missing = loadClient({})
for _, query in ipairs({ 'GetAddOnMetadata', 'GetContainerNumSlots', 'GetContainerItem', 'GetItemInfo', 'GetSpellInfo' }) do
    assert(missing.capabilities[query] == false and missing[query] == nil)
end
print('PASS: independent legacy, modern, mixed, and missing client queries')
