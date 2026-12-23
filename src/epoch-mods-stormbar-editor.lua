-- Settings and right-click commands for StormBar.
local E=EpochModsStormscion
local B=E.StormBar

local EDGES={'TOP','BOTTOM','LEFT','RIGHT'}
local EDGE={TOP='Top',BOTTOM='Bottom',LEFT='Left',RIGHT='Right'}
local SIZES={{'compact','Compact'},{'normal','Normal'},{'full','Full'}}
local THEMES={{'storm','Storm'},{'native','Native'},{'tooltip','Plain tooltip'},{'rock','Slate'},
    {'parchment','Dark parchment'},{'marble','Blue marble'},{'atlas','World map trim'},
    {'glass','Glass'},{'laurel','Carved laurel'},{'clear','Clear'}}
local ART={{'none','Off'},{'wood','Carved corners'},{'silver','Silver filigree'},
    {'dwarf','Native gryphons'},{'lion','Native lions'},
    {'gryphon','Gryphons'},{'stone','Stone guardians'},{'steel','Runed steel'}}
local DISPLAY={{'icon','Icon only'},{'iconValue','Icon + value'},{'iconText','Icon + text and value'},
    {'value','Value only'},{'text','Text + value'},{'label','Label only'}}
local ANCHORS={'left','center','right'}
local ANCHOR={left='Left',center='Center',right='Right'}
local VERTICAL={left='Top',center='Center',right='Bottom'}
local SPACE_WIDTHS={4,8,16,24,32}
local SINGLE={bags=true,menu=true,gear=true,gearrack=true,storm=true,stormui=true,character=true,
    spellbook=true,spells=true,talents=true,achievements=true,questlog=true,social=true,pvp=true,
    dungeonfinder=true,help=true,settings=true}
local PRESETS={
    {name='Default strip', slots={
        {'left','bags'},{'left','gold'},{'left','gear'},{'center','zone'},
        {'right','performance'},{'right','clock'},{'right','menu'}}},
    {name='Utility rail', slots={
        {'left','character'},{'left','spellbook','spells'},{'left','talents'},
        {'center','bags'},{'center','gear','gearRack','gearrack'},{'right','friends'},
        {'right','storm','stormUI','stormui'},{'right','menu'}}},
    {name='Leveling strip', slots={
        {'left','experience','xp'},{'left','quests','questlog'},{'center','zone'},
        {'right','reputation','rep'},{'right','durability','repairs'},{'right','bags'},{'right','menu'}}},
}
local WIDTH,HEIGHT=550,478
local editor,combatWatcher,contextAnchor,contextSource,contextMenu,editorMenu
local view={edge='TOP',row=1,page='Bar'}

local function canEdit()
    return not InCombatLockdown()
end

local function enableButton(button,enabled)
    if enabled then button:Enable() else button:Disable() end
end

local function say(message)
    if E.Print then E.Print(message) end
end

local function indexOf(list,item)
    for i,value in ipairs(list) do if value==item then return i end end
end

local function vertical(edge)
    return edge=='LEFT' or edge=='RIGHT'
end

local function anchorName(bar,anchor)
    return (vertical(bar.edge) and VERTICAL or ANCHOR)[anchor or 'left']
end

local function stack(edge,enabledOnly)
    local bars={}
    for _,bar in ipairs(B.DB().bars) do
        if bar.edge==edge and (not enabledOnly or bar.enabled~=false) then bars[#bars+1]=bar end
    end
    return bars
end

local function optionLabel(options,value)
    for _,option in ipairs(options) do if option[1]==value then return option[2] end end
end

local function barName(bar)
    return EDGE[bar.edge]..' · '..optionLabel(SIZES,bar.size)..(bar.enabled==false and ' (hidden)' or '')
end

local function widgetName(id)
    local widget=B.widgets[id]
    return widget and widget.name or (id=='space' and 'Space' or id=='divider' and 'Divider' or id)
end

local function available(id)
    local widget=B.widgets[id]
    if not widget then return false end
    if type(widget.available)=='function' then return widget.available() end
    return widget.available~=false
end

local reasons={
    gear='Needs Gear Rack and a profile',guild='Needs guild membership and the social panel',
    dungeonfinder='Needs the Dungeon Finder UI',durability='Needs the character window',
    zone='Needs the world map',coords='Needs the world map',bags='Needs the bag UI',
    menu='Needs the game menu',quests='Needs the quest log',questlog='Needs the quest log',
}
local function unavailable(id)
    return reasons[id] or 'Needs the native '..widgetName(id)..' shortcut'
end

local related={
    bags={'bags'},gear={'itemrack'},zone={'minimapControls','minimapLayout'},coords={'minimapControls'},
    durability={'automation','repair','vendorRepair.enabled','bags'},character={'interface','characterSheet'},
    xp={'interface','experience'},quests={'questing'},questlog={'questing'},storm={'general'},
    menu={'actionBars','action_layout'},settings={'interface'},
}

local function single(id)
    local widget=B.widgets[id]
    if not widget then return false end
    if widget.singleInstance~=nil then return widget.singleInstance end
    return SINGLE[id:lower()] or id:match('^launcher[:_]')~=nil
end

local function widgetLocation(id,preferredBar,preferredRow)
    local foundBar,foundRow,foundWidget
    for _,bar in ipairs(B.DB().bars) do
        for row,list in ipairs(bar.rows) do
            for _,w in ipairs(list) do
                if w.id==id then
                    local here=bar==preferredBar and row==preferredRow
                    if here and w.hidden then return bar,row,w end
                    if not preferredBar and not w.hidden and bar.enabled~=false then return bar,row,w end
                    if not foundWidget or here then foundBar,foundRow,foundWidget=bar,row,w end
                end
            end
        end
    end
    return foundBar,foundRow,foundWidget
end

local function selectBar(bar,row,w,page)
    view.edge,view.bar,view.row,view.widget=bar.edge,bar,row or 1,w
    if page then view.page=page end
end

local function change(action)
    if not canEdit() then return end
    local result=action()
    if result==false then return end
    if result=='opacity' then B.RefreshOpacity() else B.Refresh() end
    B.UpdateEditor()
end

local function setHover(bar,value)
    if (bar.hover==true)==value then return end
    bar.hover=value
    bar.reserve=not value
end

local function fitsWith(edge,adding,leaving)
    return B.CanPlace(adding,edge,adding.size,leaving)
end

local function moveBar(bar,edge,swap)
    local bars=B.DB().bars
    local index=indexOf(bars,bar)
    if not index or edge==bar.edge then return false end
    if swap then
        local other=indexOf(bars,swap)
        if not other or swap.edge~=edge or not fitsWith(edge,bar,swap) or not fitsWith(bar.edge,swap,bar) then return false end
        bars[index],bars[other]=swap,bar
        swap.edge=bar.edge
    else
        if not B.CanPlace(bar,edge,bar.size) then return false end
        table.remove(bars,index)
        bars[#bars+1]=bar
    end
    bar.edge=edge
    if view.bar==bar then view.edge=edge end
    if swap and view.bar==swap then view.edge=swap.edge end
end

local function placeWidget(bar,row,w,at,anchor,fromBar,fromRow)
    local target=bar.rows[row]
    if not target then target={};bar.rows[row]=target end
    if fromBar then
        local source=fromBar.rows[fromRow]
        if not indexOf(source,w) then return false end
        B.MoveWidget(source,w,target,anchor or w.anchor or 'left',at or #target+1)
        return
    end
    at=math.max(1,math.min(at or #target+1,#target+1))
    w.anchor=anchor or w.anchor or 'left'
    table.insert(target,at,w)
end

local function adjacentWidget(list,w,direction)
    local index=indexOf(list,w)
    if not index then return end
    for i=index+direction,direction<0 and 1 or #list,direction do
        if (list[i].anchor or 'left')==(w.anchor or 'left') then return index,i end
    end
end

local function addWidget(bar,row,id,at,anchor)
    local owner,ownerRow,w=widgetLocation(id,bar,row)
    if owner==bar and ownerRow==row and w.hidden then
        placeWidget(bar,row,w,at,anchor,owner,ownerRow)
        w.hidden=false
    elseif single(id) and w then
        if owner==bar and ownerRow==row then return false end
        placeWidget(bar,row,w,at,anchor,owner,ownerRow)
        w.hidden=false
    else
        w={id=id,anchor=anchor or 'left',hidden=false}
        if id=='space' then w.width=8 end
        placeWidget(bar,row,w,at,anchor)
    end
    if view.bar==bar and view.page=='Contents' then selectBar(bar,row,w,'Contents') end
end

local function item(label,action,disabled,checked,icon)
    return {label=label,action=action,disabled=disabled,checked=checked,icon=icon,heading=not action}
end

local function mutate(label,action,disabled,checked,icon)
    return item(label,function() change(action) end,disabled,checked,icon)
end

local function toggle(label,target,key,after,disabled)
    local option=mutate(label,function()
        target[key]=not target[key]
        if after then after() end
    end,disabled,target[key]==true)
    option.checkbox=true
    return option
end

local function choose(anchor,options,context,position)
    if not canEdit() or #options==0 then return end
    for i,option in ipairs(options) do
        option.value=i
        if option.label=='Hide bar' or option.label=='Bar settings' or option.label=='Reset this bar' then option.separator=true end
    end
    local menu=E.ResourceChoiceMenu(anchor,options,nil,function(index)
        local option=options[index]
        if canEdit() and option and not option.disabled and option.action then option.action(anchor) end
    end,{stormbar=true,columns=options.columns})
    if context then
        contextMenu={frame=menu,anchor=anchor}
        if not menu or not menu:IsShown() or not position then return end
        local edge,x,y=position[1],position[2],position[3]
        local scale=menu:GetEffectiveScale()
        local w,h=menu:GetWidth(),menu:GetHeight()
        x,y=x/scale,y/scale
        if edge=='BOTTOM' then y=y+h+4 else y=y-4 end
        if edge=='RIGHT' then x=x-w-4 else x=x+4 end
        menu:ClearAllPoints()
        menu:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',x,y)
    else
        editorMenu={frame=menu,anchor=anchor}
    end
    return menu
end

local function menuShown(menu)
    return menu and menu.frame and menu.frame:IsShown() and menu.frame.anchor==menu.anchor
end
function B.ContextOnEdge(edge)
    return contextSource and contextSource.bar and contextSource.bar.edge==edge and menuShown(contextMenu)
end

local function hideMenu(menu)
    if menuShown(menu) then menu.frame:Hide() end
end

local function enumOptions(options,current,apply,includeDefault)
    local items={}
    if includeDefault then
        items[1]=mutate(includeDefault,function() return apply(nil) end,nil,current==nil)
    end
    for _,entry in ipairs(options or {}) do
        local key,label=entry[1],entry[2]
        items[#items+1]=mutate(label,function() return apply(key) end,nil,current==key)
    end
    return items
end

local function guardedBar(bar,action)
    return function(...)
        if indexOf(B.DB().bars,bar) then return action(...) end
        return false
    end
end

local function guardedWidget(bar,row,w,action)
    return guardedBar(bar,function(...)
        if indexOf(bar.rows[row] or {},w) then return action(...) end
        return false
    end)
end

local function setBar(bar,key)
    return guardedBar(bar,function(value) bar[key]=value end)
end

local function setWidget(bar,row,w,key)
    return guardedWidget(bar,row,w,function(value) w[key]=value end)
end

local function iconOptions(bar,row,w,widget)
    local apply=setWidget(bar,row,w,'icon')
    local label=optionLabel(widget.icons,w.icon)
    local default=widget.defaultIconLabel or 'Default'
    local options={mutate(default,function() return apply(nil) end,nil,
        w.icon==nil or widget.defaultIconLabel and not label,not widget.iconStyle and widget.icon)}
    for _,entry in ipairs(widget.icons) do
        local key,caption=entry[1],entry[2]
        options[#options+1]=mutate(caption,function() return apply(key) end,nil,w.icon==key,not widget.iconStyle and key)
    end
    return options,label or default
end

local function openArrangement(bar,row)
    if not canEdit() then return end
    if B.Editing() then B.OpenSettings(bar,row);return end
    local setup=E.Setup
    if setup and setup.StartArrangement then
        local ok,message=setup.StartArrangement('stormbar')
        if ok then B.OpenSettings(bar,row)
        elseif message then say(message) end
    else
        say('Arrange frames is unavailable.')
    end
end

local function insertOptions(bar,row,at,anchor,query)
    local options={columns=2,query=query}
    for _,id in ipairs(B.order) do
        local owner,ownerRow,w=widgetLocation(id,bar,row)
        local here=owner and owner==bar and ownerRow==row
        local widget=B.widgets[id]
        local missing=not available(id)
        local label='Add '..widget.name
        if missing then label=widget.name..' · '..unavailable(id)
        elseif here and w.hidden then label='Show '..widget.name
        elseif owner and not here and single(id) then label='Move '..widget.name..' from '..EDGE[owner.edge]
        elseif here and single(id) then label=widget.name..' · Already here' end
        local option=mutate(label,guardedBar(bar,function()
            if not available(id) then return false end
            return addWidget(bar,row,id,at,anchor)
        end),not bar or missing or here and single(id) and not w.hidden,here and not w.hidden,widget.icon)
        option.searchOnly=missing
        option.search=widget.name..' '..id..(id=='durability' and ' repair' or id=='dungeonfinder' and ' lfg queue dungeon finder' or '')
        options[#options+1]=option
    end
    table.sort(options,function(a,b)
        if (not not a.disabled)~=(not not b.disabled) then return not a.disabled end
        return a.label<b.label
    end)
    options.filter=function(value)
        local results={}
        local query=value:lower():match('^%s*(.-)%s*$')
        for _,option in ipairs(options)do
            local text=option.search or option.label
            if query=='' and not option.searchOnly or query~='' and
               (text:lower():find(query,1,true) or E.ConfigSearch and E.ConfigSearch.Match(query,text))then
                results[#results+1]=option
            end
        end
        if #results==0 then results[1]=item('No matching widgets.') end
        return results
    end
    return options
end

local function hideBar(bar)
    return mutate('Hide bar',guardedBar(bar,function() bar.enabled=false end))
end

local seedBar
local function resetBar(bar)
    local replacement=B.NewBar(bar.edge,bar.size)
    B.CopyStyle(replacement,bar)
    replacement.enabled=bar.enabled
    for key in pairs(bar) do bar[key]=nil end
    for key,value in pairs(replacement) do bar[key]=value end
    seedBar(bar)
end

local edgeOptions
local function moveCommand(bar,open,back)
    return item('Move bar to',function(anchor)
        open(edgeOptions(bar,anchor,open,back),back)
    end)
end
local function barCommands(bar,row,at,anchor,open,back)
    return {
        item('Add widget',function() open(insertOptions(bar,row,at,anchor),back) end),
        mutate('Add divider',guardedBar(bar,function() addWidget(bar,row,'divider',at,anchor) end)),
        mutate('Add space',guardedBar(bar,function() addWidget(bar,row,'space',at,anchor) end)),
        item('Appearance',function()
            B.OpenSettings(bar)
            if editor then
                view.page='Appearance'
                editor.scroll:SetVerticalScroll(0)
                B.UpdateEditor()
            end
        end),
        item('Bar settings',function() B.OpenSettings(bar) end),
        item('Arrange',function() openArrangement(bar,row) end),
        moveCommand(bar,open,back),
        hideBar(bar),
        item('Reset this bar',function()
            open({
                item('Restore default settings and contents for '..barName(bar)..'?'),
                mutate('Reset this bar',guardedBar(bar,function() resetBar(bar) end)),
            },back)
        end),
    }
end

local function moveWidgetOptions(bar,row,w)
    local options={}
    for _,destination in ipairs(B.DB().bars) do
        local targetRow=1
        if destination~=bar then
                options[#options+1]=mutate(barName(destination),
                    guardedWidget(bar,row,w,function()
                        if not indexOf(B.DB().bars,destination) then return false end
                        if placeWidget(destination,targetRow,w,nil,w.anchor,bar,row)==false then return false end
                        if view.widget==w then selectBar(destination,targetRow,w,'Contents') end
                    end))
        end
    end
    if #options==0 then options[1]=item('Add another bar first.') end
    return options
end

local function widgetCommands(bar,row,w,open,back)
    local list=bar.rows[row]
    local positions={}
    for _,anchor in ipairs(ANCHORS) do positions[#positions+1]={anchor,anchorName(bar,anchor)} end
    local options={
        item('Placement',function() open(enumOptions(positions,w.anchor or 'left',setWidget(bar,row,w,'anchor')),back) end),
    }
    for _,direction in ipairs({-1,1}) do
        options[#options+1]=mutate(direction<0 and 'Move earlier' or 'Move later',guardedWidget(bar,row,w,function()
            local i,j=adjacentWidget(list,w,direction)
            if not i then return false end
            list[i],list[j]=list[j],list[i]
        end),not adjacentWidget(list,w,direction))
    end
    options[#options+1]=item('Move to bar',function() open(moveWidgetOptions(bar,row,w),back) end)
    if w.id~='space' and w.id~='divider' then
        options[#options+1]=item('Display',guardedWidget(bar,row,w,function()
            B.OpenDestination('widget:'..w.id,bar,row,w)
        end))
        local widget=B.widgets[w.id]
        if widget and widget.iconStyle then
            options[#options+1]=item('Icon',guardedWidget(bar,row,w,function()
                local choices=iconOptions(bar,row,w,widget)
                open(choices,back)
            end))
        end
        local route=related[w.id]
        if route and E.ConfigSearch and E.GetConfigDestination(route[1]) and
            (route[1]=='general' or E.CPA.schemas[route[1]]) then
            options[#options+1]=item('Open related settings',function()
                if E.Setup and E.Setup.globalLayout then say('Lock or cancel Arrange frames first.');return end
                B.CloseEditor()
                if E.OpenConfig()==false then return end
                E.ConfigSearch.OpenDestination(unpack(route))
            end)
        end
    end
    if w.id=='space' or w.id=='divider' then
        options[#options+1]=item('Widget options',function() B.OpenSettings(bar,row,w) end)
    end
    options[#options+1]=mutate(w.hidden and 'Show' or 'Hide',guardedWidget(bar,row,w,function() w.hidden=not w.hidden end))
    if w.id=='space' or w.id=='divider' then
        options[#options+1]=mutate('Remove '..widgetName(w.id):lower(),guardedWidget(bar,row,w,function()
            table.remove(list,indexOf(list,w))
        end))
    end
    return options
end

local function contextPosition(edge)
    if not GetCursorPosition then return end
    local x,y=GetCursorPosition()
    return {edge,x,y}
end

local function watchCombat()
    if combatWatcher then return end
    combatWatcher=CreateFrame('Frame')
    combatWatcher:RegisterEvent('PLAYER_REGEN_DISABLED')
    combatWatcher:SetScript('OnEvent',function() B.CloseEditor() end)
end

function B.Context(frame,bar,row,w,insertionIndex)
    if not canEdit() or not E.ResourceChoiceMenu or not frame or not bar or not indexOf(B.DB().bars,bar) then return end
    local wasOpen=menuShown(contextMenu) and contextSource==frame
    hideMenu(contextMenu)
    hideMenu(editorMenu)
    if wasOpen then return end
    watchCombat()
    row=1
    local list=bar.rows[row] or {}
    local widgetIndex=w and indexOf(list,w)
    if w and not widgetIndex then return end
    local at=tonumber(insertionIndex)
    at=at and math.max(1,math.min(#list+1,math.floor(at))) or (widgetIndex and widgetIndex+1) or #list+1
    local anchor=(w or list[at] or list[at-1] or {}).anchor or 'left'
    local position=contextPosition(bar.edge)
    contextSource=frame
    if not w and position and (at==#list+1 or #list==0) then
        local bounds=frame.panel or frame
        if bounds.GetLeft and bounds.GetTop and bounds:GetLeft() and bounds:GetTop() then
            local scale=bounds:GetEffectiveScale()
            local span=vertical(bar.edge) and bounds:GetHeight() or bounds:GetWidth()
            local along=vertical(bar.edge) and bounds:GetTop()-position[3]/scale or position[2]/scale-bounds:GetLeft()
            if span>0 then anchor=along<span/3 and 'left' or along>span*2/3 and 'right' or 'center' end
        end
    end
    local menuAnchor=frame
    if position then
        -- The source tile can disappear when a hover bar retracts behind the menu.
        contextAnchor=contextAnchor or CreateFrame('Frame',nil,UIParent)
        contextAnchor:SetSize(1,1)
        contextAnchor:ClearAllPoints()
        local scale=UIParent:GetEffectiveScale()
        contextAnchor:SetPoint('CENTER',UIParent,'BOTTOMLEFT',position[2]/scale,position[3]/scale)
        menuAnchor=contextAnchor
    end
    local root,showBar
    local function open(options,back)
        if not indexOf(B.DB().bars,bar) then return end
        if back then
            local previous=item('Back',back);previous.back=true
            table.insert(options,1,previous)
        end
        return choose(menuAnchor,options,true,position)
    end
    showBar=function()
        local options=barCommands(bar,row,at,anchor,open,showBar)
        table.insert(options,1,item(barName(bar)..' · '..anchorName(bar,anchor)))
        return open(options,w and root or nil)
    end
    root=function()
        if not w then return showBar() end
        if not indexOf(bar.rows[row] or {},w) then return end
        local options=widgetCommands(bar,row,w,open,root)
        table.insert(options,1,item(widgetName(w.id)..' · '..barName(bar)))
        options[#options+1]=item('Bar',showBar)
        options[#options+1]=moveCommand(bar,open,root)
        options[#options+1]=hideBar(bar)
        return open(options)
    end
    return root()
end

local function menuValue(label,value,options,disabled)
    return {label=label,caption=value,options=options,disabled=disabled}
end

local function checkValue(label,checked,action,disabled)
    return {label=label,caption=checked and 'On' or 'Off',action=action,disabled=disabled}
end

local function actionRow(label,caption,action,disabled)
    return {label=label,caption=caption,action=action,disabled=disabled}
end

local function destinationRow(id,entry)
    entry.destination=id
    return entry
end

local function numberRow(label,value,low,high,unit,apply,options)
    return {label=label,value=value,maxLength=3,options=options,caption=options and 'Presets' or 'Apply',input=function(input)
        local number=tonumber(input)
        if not number or number<low or number>high or number~=math.floor(number) then
            say(('%s accepts a whole number from %d to %d%s.'):format(label,low,high,unit))
            return false
        end
        change(function() return apply(number) end)
        return true
    end}
end

seedBar=function(bar,edgeOnly)
    local used={}
    for _,other in ipairs(B.DB().bars) do
        if other~=bar and (not edgeOnly or other.edge~=bar.edge) then
            for _,row in ipairs(other.rows) do
                for _,w in ipairs(row) do if single(w.id) then used[w.id]=true end end
            end
        end
    end
    local seeded={}
    for index,row in ipairs(bar.rows) do
        for i=#row,1,-1 do
            local id=row[i].id
            if used[id] or (index>1 and seeded[id]) then table.remove(row,i) end
        end
        for _,w in ipairs(row) do
            seeded[w.id]=true
            if single(w.id) then used[w.id]=true end
        end
    end
    local db=B.DB()
    return B.CopyStyle(bar,db.bars[1] or db.lastStyle)
end

local function addBar(edge)
    if not B.CanPlace(nil,edge,'compact') then return false end
    local db=B.DB()
    local bar=seedBar(B.NewBar(edge,'compact'))
    db.bars[#db.bars+1]=bar
    selectBar(bar,1,nil,'Bar')
end

edgeOptions=function(bar,anchor,open,back)
    local options={}
    for _,edge in ipairs(EDGES) do
        if edge~=bar.edge then
            local direct=B.CanPlace(bar,edge,bar.size)
            if direct then
                options[#options+1]=mutate(EDGE[edge],function() return moveBar(bar,edge) end)
            else
                for _,other in ipairs(stack(edge)) do
                    if fitsWith(edge,bar,other) and fitsWith(bar.edge,other,bar) then
                        local label='Swap with '..barName(other)
                        options[#options+1]=item(label,function()
                            local confirm={
                                item(barName(bar)..' moves to '..EDGE[edge]),
                                item(barName(other)..' moves to '..EDGE[bar.edge]),
                                mutate('Confirm swap',function() return moveBar(bar,edge,other) end),
                                item('Cancel',function() end),
                            }
                            if open then open(confirm,back) else choose(anchor,confirm) end
                        end)
                    end
                end
            end
        end
    end
    return options
end

local function presetSlots(preset)
    local slots={}
    for _,group in ipairs(preset.slots) do
        for index=2,#group do
            local id=group[index]
            if available(id) then
                slots[#slots+1]={id=id,anchor=group[1],hidden=false}
                break
            end
        end
    end
    return slots
end

local function presetBar(preset,edge)
    local bar=B.NewBar(edge,'compact')
    bar.rows={presetSlots(preset),{}}
    return seedBar(bar,true)
end

local function presets(edge,anchor)
    local options={}
    for _,preset in ipairs(PRESETS) do
        options[#options+1]=item(preset.name,function()
            local candidate=presetBar(preset,edge)
            local names={}
            for _,w in ipairs(candidate.rows[1]) do names[#names+1]=widgetName(w.id) end
            local preview={item('Apply to '..EDGE[edge]..' edge?'),
                mutate('Apply preset',function()
                    local bars=B.DB().bars
                    local bar=presetBar(preset,edge)
                    if #bar.rows[1]==0 then return false end
                    for i=#bars,1,-1 do if bars[i].edge==edge then table.remove(bars,i) end end
                    bars[#bars+1]=bar
                    selectBar(bar,1,nil,'Bar')
                end,#names==0),
                item('Cancel',function() end)}
            for _,name in ipairs(names) do preview[#preview+1]=item(name) end
            if #names==0 then preview[#preview+1]=item('No available widgets for this preset on this edge.') end
            choose(anchor,preview)
        end)
    end
    return options
end

local function barRows(bar)
    local rows={}
    if not bar then return {{label='Add a Compact bar or choose a preset to get started.'}} end
    rows[#rows+1]=menuValue('Size',optionLabel(SIZES,bar.size),enumOptions(SIZES,bar.size,setBar(bar,'size')))
    rows[#rows+1]=numberRow('Widget spacing',bar.gap or 4,0,128,'',setBar(bar,'gap'))
    rows[#rows+1]=menuValue('Default display',optionLabel(DISPLAY,bar.display),enumOptions(DISPLAY,bar.display,setBar(bar,'display')))
    if vertical(bar.edge) then rows[#rows+1]={label='Side bars show icons. The display preference is saved.'} end
    rows[#rows+1]={label='Visibility and space',heading=true}
    local modes={{true,'Hide'},{'dim','Dim to 20%'},{false,'Stay visible'}}
    local mode=bar.combat
    if mode==nil then mode=true end
    rows[#rows+1]=destinationRow('combat',menuValue('In combat',optionLabel(modes,mode),enumOptions(modes,mode,setBar(bar,'combat'))))
    rows[#rows+1]=checkValue('Reveal on hover',bar.hover,function()
        change(guardedBar(bar,function() setHover(bar,not bar.hover) end))
    end)
    rows[#rows+1]=checkValue('Reserve space',bar.reserve,function() change(guardedBar(bar,function() bar.reserve=not bar.reserve end)) end)
    rows[#rows+1]=actionRow('Arrange frames','Arrange',function() openArrangement(bar,view.row) end)
    rows[#rows+1]=destinationRow('edge',actionRow('Move to edge','Choose',function(anchor) choose(anchor,edgeOptions(bar,anchor)) end))
    rows[#rows+1]=actionRow('Reset appearance and contents','Reset',function(anchor)
        choose(anchor,{
            item('Restore defaults for '..barName(bar)..'?'),
            mutate('Reset this bar',guardedBar(bar,function() resetBar(bar) end)),
            item('Cancel',function() end),
        })
    end)
    return rows
end

local function appearanceRows(db)
    local style=db.bars[1] or db.lastStyle or B.NewBar()
    local defaults={opacity=.95,intensity=1,art='none',theme='storm'}
    local labels={opacity='Opacity',intensity='Art intensity',art='End artwork',theme='Theme'}
    local function read(key)
        local current=B.DB()
        local first=current.bars[1] or current.lastStyle or defaults
        local value=first[key] or defaults[key]
        for _,bar in ipairs(current.bars) do
            if (bar[key] or defaults[key])~=value then return end
        end
        return value
    end
    local function apply(current,key,value)
        current.lastStyle=B.CopyStyle({},current.bars[1] or current.lastStyle or defaults)
        current.lastStyle[key]=value
        for _,bar in ipairs(current.bars) do bar[key]=value end
    end
    local function setter(key,scale)
        return function(value)
            if scale then value=value/scale end
            local before=read(key)
            apply(db,key,value)
            if E.SessionReview then
                E.SessionReview.Edit('stormbar.'..key,'StormBar · '..labels[key],before,value,
                    function()return read(key)end,function(old)
                        apply(B.DB(),key,old)
                        if key=='opacity' then B.RefreshOpacity() else B.Refresh() end
                        B.UpdateEditor()
                    end)
            end
            if key=='opacity' then return 'opacity' end
        end
    end
    return {
        {label='Applies to all bars',heading=true},
        menuValue('Theme',optionLabel(THEMES,style.theme),enumOptions(THEMES,style.theme,setter('theme'))),
        destinationRow('opacity',numberRow('Opacity (%)',math.floor((style.opacity or .95)*100+.5),0,100,'%',setter('opacity',100))),
        menuValue('End artwork',optionLabel(ART,style.art),enumOptions(ART,style.art,setter('art'))),
        numberRow('Art intensity (%)',math.floor((style.intensity or 1)*100+.5),0,100,'%',setter('intensity',100)),
    }
end

local TRACKS={{'line','Widget line'},{'fill','Widget fill'},{'barLine','Bar line'},{'barFill','Bar fill'}}
local progressLabels={xp='XP and rested bonus',reputation='Watched faction',bags='Bag space used',
    durability='Lowest durability',quests='Quests ready'}
local function displayRow(bar,row,w,rows)
    local widget=B.widgets[w.id]
    local fontSize=bar.size=='compact' and 11 or 12
    local defaultLabel=widget and widget.defaultDisplay and 'Default icon' or 'Use bar default'
    rows[#rows+1]=menuValue('Display',w.display and optionLabel(DISPLAY,w.display) or defaultLabel,
        enumOptions(DISPLAY,w.display,setWidget(bar,row,w,'display'),defaultLabel))
    if widget and widget.progress then
        local apply=guardedWidget(bar,row,w,function(style) B.SetTrack(bar.rows[row],w,style) end)
        rows[#rows+1]=menuValue('Progress',optionLabel(TRACKS,w.track) or 'Off',enumOptions(TRACKS,w.track,apply,'Off'))
        if w.track then
            rows[#rows+1]={label=progressLabels[w.id]..(B.BarTrack(w.track) and ' · spans this bar' or ' · widget only')}
        end
    end
    if vertical(bar.edge) then rows[#rows+1]={label='Side bars keep icons and progress. Hover for values.'} end
    if widget and widget.values and #widget.values>0 then
        rows[#rows+1]=menuValue('Value',optionLabel(widget.values,w.value) or 'Default',
            enumOptions(widget.values,w.value,setWidget(bar,row,w,'value'),'Default'))
    end
    if widget and widget.icons and #widget.icons>0 then
        local options,caption=iconOptions(bar,row,w,widget)
        rows[#rows+1]=menuValue('Icon',caption,options)
    end
    rows[#rows+1]={label='Custom label',value=w.label or '',maxLength=32,measure=true,caption='Reset',
        fallback=widgetName(w.id),fontSize=fontSize,input=function(input)
            local cleaned=input:gsub('[%c|]',''):match('^%s*(.-)%s*$')
            change(function() return setWidget(bar,row,w,'label')(cleaned~='' and cleaned or nil) end)
        end,action=function()
            change(function() return setWidget(bar,row,w,'label')(nil) end)
        end}
    if w.id=='durability' then
        rows[#rows+1]=checkValue('Only show below 20%',w.lowOnly~=false,function()
            change(guardedWidget(bar,row,w,function() w.lowOnly=w.lowOnly==false end))
        end)
    end
    if w.id=='bags' and bar.size~='compact' then
        rows[#rows+1]=checkValue('Individual bags in hover tray',w.bagTray~=false,function()
            change(guardedWidget(bar,row,w,function() w.bagTray=w.bagTray==false end))
        end)
    end
end

local function contentsRows(bar,row,w)
    if not bar then return {{label='Add a bar to customize its contents.'}} end
    local list=bar.rows[row] or {}
    local rows={}
    if w then
        rows[#rows+1]=actionRow(widgetName(w.id)..' / '..anchorName(bar,w.anchor),'Back to contents',function()
            view.widget=nil
            B.UpdateEditor()
        end)
        if w.id=='space' then
            local options={}
            for _,width in ipairs(SPACE_WIDTHS) do
                options[#options+1]=mutate(tostring(width),function() return setWidget(bar,row,w,'width')(width) end,nil,w.width==width)
            end
            rows[#rows+1]=numberRow('Spacer width',w.width or 8,1,128,'',setWidget(bar,row,w,'width'),options)
        elseif w.id~='divider' then
            displayRow(bar,row,w,rows)
        end
        rows[#rows+1]=actionRow('Placement, movement and visibility','Commands',function(anchor)
            local function open(options) choose(anchor,options) end
            open(widgetCommands(bar,row,w,open))
        end)
        if w.hidden then
            rows[#rows+1]=actionRow('Hidden on this bar','Show '..widgetName(w.id),function()
                change(guardedWidget(bar,row,w,function() w.hidden=false end))
            end,not available(w.id))
        end
        if B.widgets[w.id] and not available(w.id) then rows[#rows+1]={label=unavailable(w.id)} end
        return rows
    end
    for _,anchor in ipairs(ANCHORS) do
        rows[#rows+1]=actionRow(anchorName(bar,anchor),'Add widget',function(button)
            local options=insertOptions(bar,row,#list+1,anchor)
            for _,id in ipairs({'divider','space'}) do
                options[#options+1]=mutate(id=='divider' and 'Add divider' or 'Add space',guardedBar(bar,function()
                    addWidget(bar,row,id,#list+1,anchor)
                end))
            end
            choose(button,options)
        end)
        for _,entry in ipairs(list) do
            if (entry.anchor or 'left')==anchor then
                local name=widgetName(entry.id)
                if entry.id=='space' then name=name..' ('..(entry.width or 8)..')' end
                local status=entry.hidden and 'Hidden' or (entry.id~='space' and entry.id~='divider' and not available(entry.id) and 'Unavailable' or 'Visible')
                rows[#rows+1]=actionRow(name..' / '..status,'Edit',function()
                    view.widget=entry
                    B.UpdateEditor()
                end)
            end
        end
    end
    return rows
end

local function generalRows(db)
    local rows={
        {label='Native controls',heading=true},
    }
    for _,entry in ipairs(B.Replacements) do
        local key=entry.key
        local state=B.ReplacementState(key)
        rows[#rows+1]=actionRow(entry.label,state.reason and state.saved and 'Clear preference' or state.saved and 'On' or 'Off',function()
            B.SetReplacement(key,not state.saved)
        end,not state.saved and not state.eligible)
        if state.reason then
            rows[#rows+1]=actionRow(state.reason,state.destination and 'Customize',function()
                B.OpenDestination(state.destination)
            end)
        end
    end
    rows[#rows+1]={label='Bars hidden in combat also hide their shortcuts. Bindings, Esc and /sui remain available.'}
    rows[#rows+1]={label='Ignore StormBar',heading=true}
    rows[#rows+1]={label='Checked frames keep their saved positions when StormBar reserves space.'}
    for _,entry in ipairs(B.EdgeNames or {}) do
        local key,label=entry,entry
        if type(entry)=='table' then key,label=entry[1],entry[2] or entry[1] end
        rows[#rows+1]=checkValue(EDGE[label] or label,db.ignore[key],function()
            change(function() db.ignore[key]=not db.ignore[key] or nil end)
        end)
    end
    return rows
end

local function scrollTo(panel,offset)
    local max=math.max(0,panel.body:GetHeight()-panel.scroll:GetHeight())
    offset=math.max(0,math.min(max,offset))
    panel.scroll:SetVerticalScroll(offset)
    enableButton(panel.up,offset>0)
    enableButton(panel.down,offset<max)
end

local function positionButton(button,parent,x,y)
    button:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
    return button
end

local function buildLine(panel,index)
    local U=E.ResourceConfigUI
    local line=CreateFrame('Frame',nil,panel.body)
    line:SetWidth(WIDTH-43)
    line.label=U.Text(line,'',4,-6,11,325)
    line.action=U.Button(line,'',138,function(button)
        local entry=line.entry
        if not canEdit() or entry.disabled then return end
        if entry.options then choose(button,entry.options)
        elseif entry.action then entry.action(button)
        elseif entry.input then line.input:ClearFocus();entry.input(line.input:GetText()) end
    end)
    line.action:SetPoint('TOPRIGHT',line,'TOPRIGHT',0,-2)
    line.input=U.EditBox(line,60,22)
    line.input:SetPoint('RIGHT',line.action,'LEFT',-6,0)
    line.input:SetScript('OnEnterPressed',function(box)
        if canEdit() then local value=box:GetText();box:ClearFocus();line.entry.input(value) end
    end)
    line.input:SetScript('OnEscapePressed',function(box)
        box:ClearFocus()
        box:SetText(tostring(line.entry.value or ''))
    end)
    line.measure=U.Text(line,'',4,-24,10,325)
    line.measurer=line:CreateFontString(nil,'OVERLAY','GameFontNormal')
    line.measurer:Hide()
    line.input:SetScript('OnTextChanged',function(box)
        local entry=line.entry
        if entry and entry.measure then
            local value=box:GetText()
            line.measurer:SetText(value~='' and value or entry.fallback)
            line.measure:SetText(('Label width: %.0f UI units. Enter to save.'):format(line.measurer:GetStringWidth()))
        end
    end)
    panel.lines[index]=line
    return line
end

local function renderRows(panel,entries)
    local y=0
    for i,entry in ipairs(entries) do
        local line=panel.lines[i] or buildLine(panel,i)
        line.entry=entry
        line.offset=y
        line:ClearAllPoints()
        line:SetPoint('TOPLEFT',panel.body,'TOPLEFT',0,-y)
        line.label:SetText(entry.label)
        line.label:SetWidth(entry.caption and (entry.input and 296 or 362) or WIDTH-52)
        if entry.heading then line.label:SetTextColor(1,.82,.5,1)
        else line.label:SetTextColor(.92,.92,.92,1) end
        local height=entry.measure and 45 or 28
        if not entry.caption and not entry.heading then
            height=math.max(height,(line.label.GetStringHeight and line.label:GetStringHeight() or 16)+12)
        end
        line:SetHeight(height)
        line.action:SetText(entry.caption or '')
        enableButton(line.action,not entry.disabled)
        if entry.caption then line.action:Show() else line.action:Hide() end
        if entry.input then
            line.input:SetWidth(entry.measure and 138 or 60)
            line.label:SetWidth(entry.measure and 209 or 296)
            line.input:SetMaxLetters(entry.maxLength)
            if entry.measure and E.CPA.Font then E.CPA.Font(line.measurer,entry.fontSize) end
            line.input:SetText(tostring(entry.value))
            line.input:Show()
        else
            line.input:Hide()
        end
        if entry.measure then line.measure:Show() else line.measure:Hide() end
        line:Show()
        y=y+height
    end
    for i=#entries+1,#panel.lines do panel.lines[i]:Hide() end
    panel.body:SetHeight(math.max(1,y))
    scrollTo(panel,panel.scroll:GetVerticalScroll())
end

local function setPage(page)
    view.page,view.widget=page,nil
    editor.scroll:SetVerticalScroll(0)
    B.UpdateEditor()
end

local function buildEditor()
    local U,C=E.ResourceConfigUI,E.CPA
    local panel=CreateFrame('Frame','StormUIStormBarEditor',UIParent)
    panel:SetSize(WIDTH,HEIGHT)
    panel:SetFrameStrata('FULLSCREEN_DIALOG')
    panel:SetFrameLevel(60)
    panel:SetPoint('CENTER')
    panel:Hide()
    local grip=CreateFrame('Frame',nil,panel)
    grip:SetPoint('TOPLEFT',panel,'TOPLEFT',0,0)
    grip:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-181,0)
    grip:SetHeight(33)
    U.Text(grip,'StormBar',12,-7,17,250):SetTextColor(1,.86,.56,1)
    C.SetArrangementPanelAppearance(panel)
    C.ConfigureArrangementPanel(panel,{grip=grip,dismiss=B.CloseEditor})
    panel.master=U.Button(panel,'',142,function()
        change(function()
            local db=B.DB()
            db.enabled=not db.enabled
        end)
        local window=E.configWindow
        if window then
            local page=window.pages[window.selectedTab]
            if page and page.module=='stormbar' and page.refresh then page.refresh() end
            if window.RefreshSidebar then window.RefreshSidebar(window.selectedTab) end
            if E.RefreshConfigFooter then E.RefreshConfigFooter() end
        end
    end)
    panel.master:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-32,-5)
    panel:HookScript('OnHide',function()
        if B.SetCustomizing then B.SetCustomizing(false) end
        hideMenu(editorMenu)
        hideMenu(contextMenu)
    end)
    panel.edges={}
    for i,edge in ipairs(EDGES) do
        panel.edges[edge]=positionButton(U.Button(panel,EDGE[edge],128,function()
            view.edge,view.bar,view.row,view.widget=edge,nil,1,nil
            if view.page~='Contents' then view.page='Bar' end
            panel.scroll:SetVerticalScroll(0)
            B.UpdateEditor()
        end),panel,12+(i-1)*132,-37)
    end
    panel.add=positionButton(U.Button(panel,'Add bar',170,function()
        change(function()
            if view.bar then view.bar.enabled=view.bar.enabled==false
            else return addBar(view.edge) end
        end)
    end),panel,12,-68)
    panel.remove=positionButton(U.Button(panel,'Remove bar',170,function(anchor)
        local bar=view.bar
        if not bar then return end
        choose(anchor,{
            item('Remove '..EDGE[bar.edge]..' bar and its widgets?'),
            mutate('Remove bar',guardedBar(bar,function()
                local db=B.DB()
                db.lastStyle=B.CopyStyle({},bar)
                table.remove(db.bars,indexOf(db.bars,bar))
                view.page='Bar'
            end)),
            item('Cancel',function() end),
        })
    end),panel,189,-68)
    positionButton(U.Button(panel,'Presets',170,function(anchor)
        choose(anchor,presets(view.edge,anchor))
    end),panel,366,-68)
    U.Divider(panel,'TOP',-100,12,.66)
    panel.tabs={}
    for i,page in ipairs({'Bar','Contents','Appearance','General'}) do
        panel.tabs[page]=positionButton(U.Button(panel,page,128,function() setPage(page) end),
            panel,12+(i-1)*132,-108)
    end
    panel.scroll=CreateFrame('ScrollFrame',nil,panel)
    panel.scroll:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-140)
    panel.scroll:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-31,32)
    panel.scroll:EnableMouseWheel(true)
    panel.scroll:SetScript('OnMouseWheel',function(self,delta)
        hideMenu(editorMenu)
        scrollTo(panel,self:GetVerticalScroll()-delta*42)
    end)
    panel.body=CreateFrame('Frame',nil,panel.scroll)
    panel.body:SetSize(WIDTH-43,1)
    panel.scroll:SetScrollChild(panel.body)
    panel.lines={}
    panel.up=U.Button(panel,'^',21,function() scrollTo(panel,panel.scroll:GetVerticalScroll()-84) end)
    panel.down=U.Button(panel,'v',21,function() scrollTo(panel,panel.scroll:GetVerticalScroll()+84) end)
    panel.up:SetPoint('RIGHT',panel.scroll,'TOPRIGHT',23,-12)
    panel.down:SetPoint('RIGHT',panel.scroll,'BOTTOMRIGHT',23,12)
    panel.status=U.Text(panel,'',12,-HEIGHT+23,10,WIDTH-24)
    return panel
end

function B.UpdateEditor()
    if not editor or not editor:IsShown() then return end
    if not canEdit() then B.CloseEditor();return end
    hideMenu(editorMenu)
    hideMenu(contextMenu)
    local db=B.DB()
    local bar=view.bar
    if not indexOf(db.bars,bar) then
        bar=stack(view.edge)[1]
        view.bar,view.widget=bar,nil
    elseif view.edge~=bar.edge then
        view.edge=bar.edge
    end
    if view.widget and (not bar or not indexOf(bar.rows[view.row] or {},view.widget)) then
        local found
        for _,other in ipairs(db.bars) do
            for row,list in ipairs(other.rows) do
                if indexOf(list,view.widget) then
                    selectBar(other,row,view.widget)
                    bar,found=other,true
                    break
                end
            end
            if found then break end
        end
        if not found then view.widget=nil end
    end
    local panel=editor
    panel.master:SetText(db.enabled and 'Disable StormBar' or 'Enable StormBar')
    for edge,button in pairs(panel.edges) do
        local current=stack(edge)[1]
        local status=not current and ' +' or current.enabled==false and ' · Hidden' or ''
        button:SetText((edge==view.edge and '> ' or '')..EDGE[edge]..status)
    end
    for page,button in pairs(panel.tabs) do enableButton(button,page~=view.page) end
    panel.add:SetText(not bar and 'Add bar' or bar.enabled==false and 'Show bar' or 'Hide bar')
    enableButton(panel.remove,bar~=nil)
    panel.status:SetText(db.enabled and (B.Editing() and 'Lock or cancel in Arrange frames.' or 'Drag widgets. Shift-drag to move a bar.')
        or 'StormBar is disabled.')
    local entries
    if view.page=='General' then entries=generalRows(db)
    elseif view.page=='Appearance' then entries=appearanceRows(db)
    elseif view.page=='Contents' then entries=contentsRows(bar,view.row,view.widget)
    else entries=barRows(bar) end
    renderRows(panel,entries)
end

function B.RefreshReplacementControls()
    if editor and editor:IsShown() and view.page=='General' then B.UpdateEditor() end
    if E.ConfigSearch and E.ConfigSearch.RefreshReplacements then E.ConfigSearch.RefreshReplacements() end
    local window=E.configWindow
    local page=window and window.pages[window.selectedTab]
    if page and page.module=='stormbar' and window:IsShown() then
        for _,row in ipairs(page.controls) do
            if row.field and row.field.replacement then row.refresh() end
        end
    end
end

function B.OpenSettings(bar,row,w)
    if not canEdit() then say('Change StormBar settings outside combat.');return end
    if not E.ResourceConfigUI or not E.CPA then return end
    hideMenu(contextMenu)
    watchCombat()
    editor=editor or buildEditor()
    if bar and indexOf(B.DB().bars,bar) then
        local r=1
        selectBar(bar,r,w,(w or row) and 'Contents' or 'Bar')
        editor.scroll:SetVerticalScroll(0)
    end
    if not editor.arrangementMoving then
        editor:SetScale(math.min(E.GetConfigScale(),(UIParent:GetWidth()-16)/WIDTH,(UIParent:GetHeight()-16)/HEIGHT))
    end
    E.CPA.ShowArrangementPanel(editor)
    if B.SetCustomizing then B.SetCustomizing(true) end
    B.UpdateEditor()
    return editor
end

-- Resolve by widget type at activation time. No row numbers, frame references
-- or profile-specific indices are stored in favorites.
function B.OpenDestination(id,bar,row,w)
    if not canEdit() then say('Change StormBar settings outside combat.');return end
    if id=='customize' then return B.OpenSettings() end
    local db=B.DB()
    local widget=id:match('^widget:(.+)$') or B.widgets[id] and id
    if widget and not w then bar,row,w=widgetLocation(widget) end
    -- A prerequisite link can lead to the bar itself when the display
    -- preferences cannot make this particular shortcut accessible.
    if bar and id==widget and not w.hidden then
        if widget=='zone' and vertical(bar.edge) then return B.OpenDestination('edge',bar) end
        if widget~='zone' and bar.hover then return B.OpenSettings(bar) end
    end
    if not bar then
        bar=indexOf(db.bars,view.bar) and view.bar or nil
        for _,candidate in ipairs(db.bars) do
            if candidate.enabled~=false and (not bar or bar.enabled==false or
                widget=='zone' and vertical(bar.edge) and not vertical(candidate.edge)) then bar=candidate end
        end
        bar=bar or db.bars[1]
    end
    local panel=B.OpenSettings(bar,widget and (row or 1),w)
    if not panel then return end
    if widget then
        if not w then
            setPage('Contents')
            local options=insertOptions(bar,1,nil,'left',widgetName(widget))
            local anchor=bar and panel.lines[1].action or panel.add
            panel.status:SetText(bar and 'Widget missing. Choose Add to place it on '..EDGE[bar.edge]..'.' or 'Add a bar before adding widgets.')
            choose(anchor,options)
        end
        return panel
    end
    setPage(id=='opacity' and 'Appearance' or 'Bar')
    for _,line in ipairs(panel.lines)do
        if line:IsShown() and line.entry.destination==id then
            scrollTo(panel,line.offset)
            if line.entry.input then line.input:SetFocus();line.input:HighlightText()
            elseif line.entry.options then choose(line.action,line.entry.options)
            else line.entry.action(line.action) end
            break
        end
    end
    return panel
end

function B.CloseEditor()
    hideMenu(contextMenu)
    hideMenu(editorMenu)
    if editor then editor:Hide() end
end
