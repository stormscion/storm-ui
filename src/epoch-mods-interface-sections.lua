local E = EpochModsStormscion
local C, I = E.CPA, E.Interface
local schema = C and C.schemas and C.schemas.interface
if not I or not schema then return end

local sections = {
    {module='actionBars',title='Action bar layout', ids={'action_layout','action_bars','actionLabels'}},
    {module='actionBars',title='Key bindings', ids={'keybinding_search'}},
    {module='actionBars',title='Casting and mouseover', ids={'action_cast','mouseover'}},
    {module='minimapControls',title='Minimap', reset='ResetMinimapSettings', ids={'minimapLayout','minimapButtons','minimapPing','minimapGroupPins'}},
    {module='tooltips',title='Tooltips', reset='ResetWorldTooltipSettings', ids={'tooltipStyle','tooltipDetails','tooltipAnchor','tooltipCombat','tooltipIds','tooltipVendor'}},
    {title='Experience display', ids={'experience'}},
    {title='Character windows', ids={'characterSheet','dressup'}},
    {title='Professions and training', ids={'professions','trainers','spellBookRanks'}},
    {title='Map and quest log', ids={'map_coordinates','questSearch'}},
    {title='Errors and notifications', ids={'errors','errorFilter','notifications'}},
}
local byID = {}
for _, section in ipairs(schema.sections) do byID[section.id] = section end
local ordered = {}
local surfaces = {
    actionBars={title='Action Bars',description='Arrange action and utility bars, edit key bindings, and configure cast behavior.',sections={}},
    minimapControls={title='Minimap',description='Customize minimap layout, controls, pings, and group markers.',sections={}},
    tooltips={title='Tooltips',description='Adjust tooltip appearance, placement, details, and item prices.',sections={}},
}
local storageOwners = {}
for _, field in ipairs(I.ActionBarEditorFields or {}) do
    if field.key then storageOwners[field.key:match('^[^.]+')]='actionBars' end
end
function I.SettingsOwner(key)
    return storageOwners[key:match('^[^.]+')] or 'interface'
end
for _, group in ipairs(sections) do
    local result, resets
    for index, id in ipairs(group.ids) do
        local section = byID[id]
        if section then
            if not result then
                result = {id=id,title=group.title,fields={},icon=section.icon}
                local destination = group.module and surfaces[group.module].sections or ordered
                destination[#destination+1] = result
            elseif #group.ids > 2 and index > 1 and id~='action_bars' then
                result.fields[#result.fields+1] = {type='separator',label=section.title}
            end
            for _, field in ipairs(section.fields) do
                if group.module then
                    field.module=field.module or 'interface'
                    if field.key and field.module=='interface' then storageOwners[field.key:match('^[^.]+')]=group.module end
                end
                if group.reset and field.type=='action' and type(field.method)=='string' and field.method:match('^Reset') then
                    resets = resets or {}
                    resets[#resets+1] = field.method
                else
                    result.fields[#result.fields+1] = field
                end
            end
            byID[id] = nil
        end
    end
    if resets then
        local methods = resets
        I[group.reset] = function()
            for _, method in ipairs(methods) do I[method]() end
            if group.reset=='ResetWorldTooltipSettings' then C.Set('interface','tooltipIds',{});C.Set('interface','tooltipVendor',true);I.ApplySurface('tooltips') end
        end
        result.fields[#result.fields+1] = {type='action',module='interface',method=group.reset,label='Reset '..group.title..' defaults',
            tooltip='Restore all settings in '..group.title..' to their defaults.'}
    end
end
for _, section in ipairs(schema.sections) do
    if byID[section.id] then ordered[#ordered+1] = section end
end
schema.sections = ordered
for id, surface in pairs(surfaces) do
    local module=id
    surface.collapsibleSections=#surface.sections>1
    C.modules[module]={ApplySettings=function() I.ApplySurface(module) end}
    C.schemas[module]=surface
end
