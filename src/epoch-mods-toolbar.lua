local E = EpochModsStormscion

-- Small monochrome symbols in a 12 x 12 grid. The native button supplies
-- its own normal, hover, pressed, and disabled backdrop art.
local glyphs = {
    categories = {{1,1,4,4},{7,1,4,4},{1,7,4,4},{7,7,4,4}},
    materials = {
        {4,1,4,1},{3,2,6,3},
        {1,6,3,1},{0,7,5,3},{8,6,3,1},{7,7,5,3},
    },
    profit = {{1,8,2,3},{5,5,2,6},{9,1,2,10}},
    sort = {
        {2,2,1,7}, {0,7,1,1}, {1,8,1,1}, {2,9,1,1}, {3,8,1,1}, {4,7,1,1},
        {6,2,2,2}, {6,5,4,2}, {6,8,6,2},
    },
    junk = {
        {4,1,4,1}, {2,2,8,2}, {3,5,1,6}, {8,5,1,6},
        {4,10,4,1}, {5,5,2,4},
    },
}

function E.CreateToolbarButton(parent, glyph, label, width, height)
    local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
    button:SetSize(width or 23, height or 19)

    local ink = {}
    for index, rect in ipairs(glyphs[glyph]) do
        local stroke = button:CreateTexture(nil, 'OVERLAY')
        stroke:SetTexture([[Interface\Buttons\WHITE8X8]])
        stroke:SetSize(rect[3], rect[4])
        if label then
            stroke:SetPoint('TOPLEFT', button, 'LEFT', 8 + rect[1], 6 - rect[2])
        else
            stroke:SetPoint('TOPLEFT', button, 'CENTER', rect[1] - 6, 6 - rect[2])
        end
        stroke:SetVertexColor(1, .84, .43)
        ink[index] = stroke
    end

    if label then
        button:SetText(label)
        local text = button:GetFontString()
        text:ClearAllPoints()
        text:SetPoint('LEFT', button, 'LEFT', 24, 0)
        text:SetPoint('RIGHT', button, 'RIGHT', -7, 0)
    end

    local enable, disable = button.Enable, button.Disable
    local muted
    function button:Enable()
        enable(self)
        if muted then
            muted = nil
            for _, stroke in ipairs(ink) do stroke:SetVertexColor(1, .84, .43) end
        end
    end
    function button:Disable()
        disable(self)
        if not muted then
            muted = true
            for _, stroke in ipairs(ink) do stroke:SetVertexColor(.54, .49, .37) end
        end
    end
    return button
end
