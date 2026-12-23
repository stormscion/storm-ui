local _, addon = ...
local version, build, interface
if type(GetBuildInfo) == "function" then
    local _
    version, build, _, interface = GetBuildInfo()
end

local legacyBuild = interface == 30300 and version == "3.3.5" and tonumber(build) == 12340
    and WOW_PROJECT_ID == nil
local eraBuild = interface == 11509 and version == "1.15.9" and WOW_PROJECT_CLASSIC
    and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC
local capabilities = {}
-- Build identity is descriptive. Each query selects its own API family.
local client = { kind = legacyBuild and "legacy" or eraBuild and "era" or "unknown",
    interface = interface, capabilities = capabilities }
addon.Client = client

-- Wrath spell events share an acting spell followed by the affected spell.
-- Keep the meter independent of the optional scrolling text module.
function client.AffectedSpell(_, _, _, id, name, school, auraType)
    if type(id) ~= "number" or id <= 0 then id = nil end
    return id, name, school, auraType
end

local function selectQuery(legacy, modern)
    if type(modern) == "function" and (not legacyBuild or type(legacy) ~= "function") then
        return modern, "modern"
    end
    if type(legacy) == "function" then return legacy, "legacy" end
    return nil, false
end

local function namespaceQuery(namespace, name)
    if type(namespace) == "table" then return namespace[name] end
end

function client.GetItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("^item:(%d+):") or link:match("^item:(%d+)$")
        or link:match("|Hitem:(%d+):") or link:match("|Hitem:(%d+)|h"))
end

client.GetAddOnMetadata, capabilities.GetAddOnMetadata = selectQuery(GetAddOnMetadata,
    namespaceQuery(C_AddOns, "GetAddOnMetadata"))
client.GetContainerNumSlots, capabilities.GetContainerNumSlots = selectQuery(GetContainerNumSlots,
    namespaceQuery(C_Container, "GetContainerNumSlots"))

local itemAt, linkAt = GetContainerItemInfo, GetContainerItemLink
local legacyContainerItem
if type(itemAt) == "function" and type(linkAt) == "function" then
    function legacyContainerItem(bag, slot)
        local texture, count, locked = itemAt(bag, slot)
        local link = linkAt(bag, slot)
        -- A partial or locked slot must not be mistaken for an empty slot.
        if texture or link or locked or type(count) == "number" and count > 0 then
            return client.GetItemIDFromLink(link), link, count, locked, true
        end
    end
end

local modernItemAt = namespaceQuery(C_Container, "GetContainerItemInfo")
local modernContainerItem
if type(modernItemAt) == "function" then
    function modernContainerItem(bag, slot)
        local item = modernItemAt(bag, slot)
        if type(item) == "table" then
            return item.itemID or client.GetItemIDFromLink(item.hyperlink), item.hyperlink, item.stackCount, item.isLocked, true
        end
    end
end
client.GetContainerItem, capabilities.GetContainerItem = selectQuery(legacyContainerItem, modernContainerItem)

local itemInfo
itemInfo, capabilities.GetItemInfo = selectQuery(GetItemInfo, namespaceQuery(C_Item, "GetItemInfo"))
if itemInfo then
    function client.GetItemInfo(item)
        local name, link, quality = itemInfo(item)
        if name then return name, link, quality end
    end
end

local modernSpellInfo = namespaceQuery(C_Spell, "GetSpellInfo")
local modernSpellQuery
if type(modernSpellInfo) == "function" then
    function modernSpellQuery(spell)
        local info = modernSpellInfo(spell)
        if type(info) == "table" and info.name then return info.name, nil, info.iconID end
    end
end
client.GetSpellInfo, capabilities.GetSpellInfo = selectQuery(GetSpellInfo, modernSpellQuery)
