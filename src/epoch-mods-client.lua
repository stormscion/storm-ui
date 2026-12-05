local _, addon = ...
local version, build, interface
if type(GetBuildInfo) == "function" then
    local _
    version, build, _, interface = GetBuildInfo()
end

local client = { kind = "unsupported", interface = interface }
addon.Client = client

local function functionsAvailable(...)
    for i = 1, select("#", ...) do
        if type(select(i, ...)) ~= "function" then return false end
    end
    return true
end

function client.GetItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("^item:(%d+):") or link:match("^item:(%d+)$")
        or link:match("|Hitem:(%d+):") or link:match("|Hitem:(%d+)|h"))
end

local function setQueries(kind, metadata, slots, containerItem, itemInfo)
    client.kind = kind
    client.GetAddOnMetadata = metadata
    client.GetContainerNumSlots = slots
    client.GetContainerItem = containerItem
    function client.GetItemInfo(item)
        local name, link, quality = itemInfo(item)
        if name then return name, link, quality end
    end
end

if interface == 11509 and version == "1.15.9" and WOW_PROJECT_CLASSIC
    and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC then
    local addons, bags, items = C_AddOns, C_Container, C_Item
    if not (addons and bags and items and functionsAvailable(addons.GetAddOnMetadata,
        bags.GetContainerNumSlots, bags.GetContainerItemInfo, items.GetItemInfo)) then
        client.reason = "Required Classic Era APIs are missing."
        return
    end

    local itemAt = bags.GetContainerItemInfo
    setQueries("era", addons.GetAddOnMetadata, bags.GetContainerNumSlots, function(bag, slot)
        local item = itemAt(bag, slot)
        if item then return item.itemID, item.hyperlink, item.stackCount end
    end, items.GetItemInfo)
elseif interface == 30300 and version == "3.3.5" and tonumber(build) == 12340
    and WOW_PROJECT_ID == nil then
    if not functionsAvailable(GetAddOnMetadata, GetContainerNumSlots, GetContainerItemInfo,
        GetContainerItemLink, GetItemInfo) then
        client.reason = "Required legacy APIs are missing."
        return
    end

    local itemAt, linkAt, idFromLink = GetContainerItemInfo, GetContainerItemLink, client.GetItemIDFromLink
    setQueries("legacy", GetAddOnMetadata, GetContainerNumSlots, function(bag, slot)
        local texture, count = itemAt(bag, slot)
        if texture then
            local link = linkAt(bag, slot)
            return idFromLink(link), link, count
        end
    end, GetItemInfo)
else
    client.reason = "Unsupported client build."
end
