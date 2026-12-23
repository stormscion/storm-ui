-- Optional LibDBIcon integration with an original-3.3.5 fallback.
local E = EpochModsStormscion
if not E then return end
local NAME = "EpochModsStormscion"
local ICON = "Interface\\Icons\\Trade_Engineering"
local state = {ready=false}
local function updateBadge()
    local button=E.minimapButton
    if not button then return end
    if not state.badge then
        local badge=CreateFrame('Frame',nil,button)
        badge:SetSize(16,16);badge:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',1,-1)
        badge:EnableMouse(false)
        local rim=badge:CreateTexture(nil,'BACKGROUND')
        rim:SetAllPoints();rim:SetTexture(1,.76,.16,1)
        local icon=badge:CreateTexture(nil,'ARTWORK')
        icon:SetSize(14,14);icon:SetPoint('CENTER');icon:SetTexCoord(.08,.92,.08,.92)
        badge.icon=icon;state.badge=badge
    end
    if state.queuedSet then
        state.badge.icon:SetTexture(state.queuedIcon or ICON)
        state.badge:Show()
    else state.badge:Hide()end
end
function E.SetGearRackMinimapIcon(name,texture,queued,queuedIcon)
    if E.StormBar and E.StormBar.Dirty then
        E.StormBar.queuedIcon=queued and queuedIcon or nil
        E.StormBar.Dirty('gear')
    end
    state.equippedSet=name
    state.queuedSet,state.queuedIcon=queued,queuedIcon
    updateBadge()
    texture=texture or ICON
    if texture==state.iconTexture then return end
    state.iconTexture=texture
    if state.broker then state.broker.icon=texture
    elseif state.icon then state.icon:SetTexture(texture)end
end
local function settings()
    EpochModsStormscionDB = EpochModsStormscionDB or {}
    local db = EpochModsStormscionDB.minimap
    if type(db) ~= "table" then db = {}; EpochModsStormscionDB.minimap = db end
    if type(db.minimapPos) ~= "number" then db.minimapPos = 225 end
    if db.hide == nil then db.hide = false end
    return db
end
local function arrangeFrames()
    if not E.Setup then return end
    local ok,message=E.Setup.StartArrangement()
    if not ok and message then E.Print(message)end
end
local function openSettings(page,section)
    if E.OpenConfig()==false or not E.configWindow then return end
    if section then E.SelectConfigSection(page,section)
    else E.SelectConfigPage(page)end
end
local function minimapLayout()
    return E.Interface and E.Interface.Minimap
end
local quickActions={arrange=arrangeFrames,
    showMinimap=function()
        local map=minimapLayout()
        if map and map.SetHidden then map.SetHidden(false)end
    end,
    settings=function()E.OpenConfig()end,
    actionbars=function()openSettings('actionBars','action_layout')end,
    playerframe=function()openSettings('playerframe')end,
    nearby=function()E.Nearby.ToggleMenu()end,
    lootRolls=function()E.TextDisplays.Rolls.Toggle()end,
    resources=function()openSettings('resources')end,
    combatText=function()openSettings('combatText')end,
    reload=function()if not InCombatLockdown()then ReloadUI()end end}
local arrangeOption={value='arrange',label='Arrange frames',icon=[[Interface\Icons\INV_Misc_Spyglass_03]],disabled=InCombatLockdown}
local reloadOption={value='reload',label='Reload UI',icon=[[Interface\Icons\Spell_Nature_TimeStop]],disabled=InCombatLockdown}
local quickOptions={
    {value='settings',label='Settings',icon=[[Interface\Icons\Trade_Engineering]]},
    arrangeOption,
    {value='actionbars',label='Action Bars',module='actionBars',settingsModule='interface',feature='actionLayout.enabled',icon=[[Interface\Icons\Ability_Warrior_SavageBlow]]},
    {value='playerframe',label='Unit Frames',module='playerframe',icon=[[Interface\Icons\INV_Misc_GroupLooking]]},
    {value='resources',label='Resources',module='resources',icon=[[Interface\Icons\INV_Potion_76]]},
    {value='combatText',label='Combat Text',module='combatText',icon=[[Interface\Icons\Ability_CriticalStrike]]},
    {value='reload',label='Reload UI',separator=true,icon=[[Interface\Icons\Spell_Nature_TimeStop]],disabled=function()return InCombatLockdown()end},
}
local function quickMenuOpen()
    return state.quickMenu and state.quickAnchor and state.quickMenu.anchor==state.quickAnchor and state.quickMenu:IsShown()
end
local function closeQuickMenu()
    if quickMenuOpen()then E.HideChoiceMenu()end
end
function E.ToggleMinimapArrangement()
    local setup=E.Setup
    if not setup or InCombatLockdown()then return end
    closeQuickMenu()
    if GameTooltip then GameTooltip:Hide()end
    if setup.globalLayout then
        local ok,message=setup.Finish(true)
        if not ok and message then E.Print(message)end
    elseif setup.layoutEditing then E.OpenSetup()
    else arrangeFrames()end
end
function E.OpenQuickMenu(anchor,minimap,hover)
    if not anchor or not E.ResourceChoiceMenu then return end
    local onMinimap=minimap or anchor==E.minimapButton
    if GameTooltip then GameTooltip:Hide()end
    local options={}
    local rack=E.ItemRackIntegration
    if onMinimap then
        if rack then rack.AppendMinimapSets(options)end
        if E.Nearby then
            options[#options+1]={value='nearby',label='Nearby targets',icon=[[Interface\Icons\Ability_Hunter_EagleEye]],separator=#options>0}
        end
        if E.TextDisplays and E.TextDisplays.Rolls and E.TextDisplays.Rolls.enabled then
            options[#options+1]={value='lootRolls',label='Loot rolls',icon=[[Interface\Buttons\UI-GroupLoot-Dice-Up]],separator=not E.Nearby and #options>0}
        end
        options[#options+1]={heading=true,label='Interface',separator=#options>0}
        local map=minimapLayout()
        if map and map.IsHidden and map.IsHidden()then
            options[#options+1]={value='showMinimap',label='Show minimap',disabled=InCombatLockdown}
        end
        options[#options+1]=arrangeOption
        options[#options+1]=reloadOption
    else
        for _,option in ipairs(quickOptions)do
            if not option.module or E.ModuleEnabled(option.module)
            and(not option.feature or E.CPA.Get(option.settingsModule or option.module,option.feature,false))then
                options[#options+1]=option
            end
        end
    end
    state.quickAnchor=anchor
    state.quickMenu=E.ResourceChoiceMenu(anchor,options,nil,function(value)
        local action=quickActions[value]
        if action then action()
        elseif rack and value=='gearCancel'then rack.CancelMinimapSet()
        elseif rack and type(value)=='string'and value:sub(1,5)=='gear:'then rack.EquipMinimapSet(value:sub(6))end
    end,onMinimap and {minimap=true,hover=hover}or true)
end
local function toggleConfig(button, mouseButton)
    if mouseButton == "RightButton" then
        E.ToggleMinimapArrangement()
        return
    end
    if mouseButton ~= "LeftButton" then return end
    closeQuickMenu()
    if E.configWindow and E.configWindow:IsShown() then E.configWindow:Hide()
    elseif E.OpenConfig then E.OpenConfig() end
end
local function tooltip(ttp)
    ttp:AddLine("Storm UI", 1, 0.82, 0)
    if state.equippedSet then ttp:AddLine("Equipped set: "..state.equippedSet,1,.86,.56)end
    if state.queuedSet then ttp:AddLine("Queued set: "..state.queuedSet,1,.76,.16)end
    local queued=E.ItemRackIntegration and E.ItemRackIntegration.queuedSet
    if queued then ttp:AddLine('Queued set: '..queued.name,.72,.84,1)end
    ttp:AddLine("Left-click to open or close settings.", 1, 1, 1)
    ttp:AddLine("Right-click to arrange or lock frames.", 1, 1, 1)
    ttp:AddLine("Hover for equipment sets and quick actions.", .7, .7, .7)
    if not state.docked then
        ttp:AddLine("Drag to move around the minimap.", 0.7, 0.7, 0.7)
    end
end
local function position(button)
    if state.docked then
        button:ClearAllPoints()
        button:SetPoint("RIGHT", MinimapZoneTextButton, "LEFT", 0, 0)
        return
    end
    local angle = math.rad(settings().minimapPos)
    local radius = Minimap:GetWidth() / 2 + 10
    local x,y=math.cos(angle),math.sin(angle)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x*radius, y*radius)
end
local function refreshPosition()
    if E.minimapButton and (state.docked or state.button)then position(E.minimapButton)end
    if not state.docked and state.library and state.library.Refresh then state.library:Refresh(NAME,settings())end
end
function E.RefreshMinimapLauncherVisibility()
    local button,map=E.minimapButton,minimapLayout()
    if not button then return end
    local dock=MinimapZoneTextButton and map and map.IsHidden and map.IsHidden()or false
    if dock==(state.docked~=nil)then return end
    closeQuickMenu()
    if dock then
        local saved={parent=button:GetParent(),level=button:GetFrameLevel(),points={}}
        for i=1,button:GetNumPoints()do saved.points[i]={button:GetPoint(i)}end
        state.docked=saved
        button:RegisterForDrag()
        button:SetScript("OnUpdate",nil)
        button:SetParent(MinimapZoneTextButton)
        button:SetFrameLevel(MinimapZoneTextButton:GetFrameLevel()+1)
        position(button)
    else
        local saved=state.docked
        state.docked=nil
        button:SetParent(saved.parent)
        button:SetFrameLevel(saved.level)
        button:RegisterForDrag("LeftButton")
        button:ClearAllPoints()
        for _,point in ipairs(saved.points)do button:SetPoint(unpack(point))end
        refreshPosition()
    end
end
local function atan2(y, x)
    if math.atan2 then return math.atan2(y,x) end
    if x > 0 then return math.atan(y/x) end
    if x < 0 then return math.atan(y/x) + (y >= 0 and math.pi or -math.pi) end
    return y > 0 and math.pi/2 or (y < 0 and -math.pi/2 or 0)
end
local function drag(button)
    if state.docked then return end
    local x,y = GetCursorPosition()
    local cx,cy = Minimap:GetCenter()
    if not cx or not cy then return end
    local scale = Minimap:GetEffectiveScale()
    if not scale or scale <= 0 then return end
    settings().minimapPos = math.deg(atan2(y/scale-cy, x/scale-cx)) % 360
    position(button)
end
local function fallback()
    if not Minimap then return end
    local b = CreateFrame("Button", "EpochModsStormscionMinimapButton", Minimap)
    b:SetSize(32,32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(Minimap:GetFrameLevel()+5)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    local icon = b:CreateTexture(nil,"BACKGROUND")
    icon:SetTexture(state.iconTexture or ICON)
    state.icon=icon
    icon:SetSize(20,20)
    icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    icon:SetTexCoord(0.08,0.92,0.08,0.92)
    local border = b:CreateTexture(nil,"OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54,54)
    border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    b:SetScript("OnClick", toggleConfig)
    b:SetScript("OnDragStart", function(self)
        if state.docked then return end
        closeQuickMenu()
        if GameTooltip then GameTooltip:Hide() end
        self:SetScript("OnUpdate", drag)
        drag(self)
    end)
    b:SetScript("OnDragStop", function(self)
        drag(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        tooltip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    position(b)
    state.button = b
    E.minimapButton = b
end
function E.SetMinimapShown(shown)
    settings().hide = not shown
    if not shown then closeQuickMenu()end
    if state.library then
        if shown then state.library:Show(NAME) else state.library:Hide(NAME) end
    elseif state.button then
        if shown then state.button:Show()
        else state.button:SetScript("OnUpdate", nil); state.button:Hide() end
    end
end
local function initialize()
    if state.ready then return end
    state.ready = true
    local db = settings()
    local broker = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
    local icon = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)
    if broker and icon and broker.NewDataObject and icon.Register and icon.Show and icon.Hide then
        local object = broker:NewDataObject(NAME, {type="launcher",text="Storm UI",
            icon=state.iconTexture or ICON,OnClick=toggleConfig,OnTooltipShow=tooltip})
        state.broker=object
        icon:Register(NAME, object, db)
        state.library = icon
        E.minimapButton = icon.GetMinimapButton and icon:GetMinimapButton(NAME)
            or icon.objects and icon.objects[NAME] or _G["LibDBIcon10_"..NAME]
    else fallback() end
    local launcher=E.minimapButton
    if launcher then
        updateBadge()
        state.events:RegisterEvent('PLAYER_REGEN_DISABLED')
        launcher:HookScript('OnEnter',function(self)
            if not InCombatLockdown()and not quickMenuOpen()then E.OpenQuickMenu(self,true,true)end
        end)
        launcher:HookScript('OnHide',function(self)
            if state.quickAnchor==self then closeQuickMenu()end
        end)
        if state.library then launcher:HookScript('OnDragStart',closeQuickMenu)end
    end
    E.SetMinimapShown(not db.hide)
    E.RefreshMinimapLauncherVisibility()
    if MainMenuMicroButton and MainMenuMicroButton.HookScript then
        MainMenuMicroButton:HookScript('OnMouseUp',function(self,button)
            if button=='RightButton' then E.OpenQuickMenu(self)end
        end)
    end
    if hooksecurefunc and UnitPopup_ShowMenu and PlayerFrameDropDown and UIDropDownMenu_AddButton then
        hooksecurefunc('UnitPopup_ShowMenu',function(menu,which,unit)
            if menu~=PlayerFrameDropDown or which~='SELF'or unit~='player'
                or (UIDROPDOWNMENU_MENU_LEVEL or 1)~=1 or InCombatLockdown()or not E.Setup then return end
            UIDropDownMenu_AddButton({text='Arrange frames',notCheckable=true,func=arrangeFrames},1)
        end)
    end
end
local event = CreateFrame("Frame")
state.events=event
event:RegisterEvent("PLAYER_LOGIN")
event:SetScript("OnEvent", function(self, name)
    if name=="PLAYER_LOGIN" then
        self:UnregisterEvent(name)
        initialize()
    elseif name=="PLAYER_REGEN_DISABLED" then
        closeQuickMenu()
    end
end)

local C,I=E.CPA,E.Interface
if C and C.schemas and C.schemas.interface and I then

function I.ArrangeMinimap()
    if not E.Setup then return end
    local ok,message=E.Setup.StartArrangement('minimap')
    if not ok and message then E.Print(message)end
end
for _,section in ipairs((C.schemas.minimapControls or C.schemas.interface).sections)do
    if section.id=='minimapLayout'then
        section.fields[#section.fields+1]={type='action',module='interface',method='ArrangeMinimap',label='Arrange minimap',toolbar=true,
            tooltip='Move the minimap or select it to change its scale, opacity and visibility.'}
        break
    end
end
end

;(function()
local E=EpochModsStormscion
local B={widgets={},order={},sizes={compact=19,normal=25,full=38},edges={'TOP','BOTTOM','LEFT','RIGHT'}}
E.StormBar=B
B.Replacements={
 {key='replaceZone',label='Replace minimap zone title',tooltip='Needs a readable Zone on a horizontal bar.'},
 {key='hideBags',label='Hide native backpack button',tooltip='Bind a bag key or show Bags on a persistent bar.'},
 {key='hideMenu',label='Replace game menu shortcut',tooltip='Show Menu on a persistent bar.'},
}
local function row(left,middle,right)
 local t={}
 for i,items in ipairs({left,middle,right})do
  for id in items:gmatch('%S+')do t[#t+1]={id=id,anchor=({'left','center','right'})[i]}end
 end
 return t
end
function B.NewBar(edge,size)
 local side=edge=='LEFT'or edge=='RIGHT'
 local first=side and row('storm quests','bags gear','friends menu')or row('bags gold gear','zone','performance clock menu')
 return {enabled=true,edge=edge or'TOP',size=size or'compact',theme='storm',art='none',opacity=.95,
  gap=4,combat=true,hover=false,reserve=true,display='iconValue',
  rows={first,{}}}
end
local styleFields={'theme','art','intensity','opacity'}
function B.CopyStyle(bar,source)
 if source then for _,key in ipairs(styleFields)do bar[key]=source[key] end end
 return bar
end
-- Retain legacy widgets when collapsing double rows and stacked bars.
function B.NormalizeBars(bars)
 local seen={}
 local i=1
 while i<=#bars do
  local bar=bars[i]
  local first=seen[bar.edge]
  if not B.sizes[bar.size]then bar.size='normal'end
  bar.rows=bar.rows or {}
  bar.rows[1]=bar.rows[1]or{}
  if bar.dual then
   for _,w in ipairs(bar.rows[2]or{})do table.insert(bar.rows[1],w)end
  end
  bar.dual=nil;bar.rows[2]={}
  if first then
   if first.enabled==false and bar.enabled~=false then
    bars[first.index],bars[i]=bar,bars[first.index]
    first,bar=bar,first
    first.index=bar.index;bar.index=nil;seen[first.edge]=first
   end
   for _,w in ipairs(bar.rows[1])do
    if bar.enabled==false then w.hidden=true end
    table.insert(first.rows[1],w)
   end
   table.remove(bars,i)
  else
   seen[bar.edge]=bar;bar.index=i;i=i+1
  end
 end
 for _,bar in ipairs(bars)do bar.index=nil;B.CopyStyle(bar,bars[1])end
 return bars
end
function B.DB()
 local d=E.Settings('stormbar')
 if type(d.bars)~='table'then d.bars={B.NewBar()}end
 if not d.singleEdge then
  B.NormalizeBars(d.bars)
  d.singleEdge=true
 end
 if d.replaceZone==nil then d.replaceZone=true end
 if type(d.ignore)~='table'then d.ignore={}end
 return d
end
function B.Vertical(bar)return bar.edge=='LEFT'or bar.edge=='RIGHT'end
-- Keep a widget's text and icon choice orthogonal to its progress layer.
function B.BarTrack(style)return style=='barLine'or style=='barFill'end
function B.SetTrack(row,widget,style)
 if B.BarTrack(style)then
  for _,other in ipairs(row)do
   if other~=widget and B.BarTrack(other.track)then
    other.track=other.track=='barLine'and'line'or'fill'
   end
  end
 end
 widget.track=style
end
function B.CanPlace(bar,edge,size,swap,bars)
 if not B.sizes[size]then return false end
 for _,other in ipairs(bars or B.DB().bars)do
  if other~=bar and other~=swap and other.edge==edge then return false end
 end
 return true
end
function B.MoveBar(bar,edge,before)
 if not B.CanPlace(bar,edge,bar.size)then
  if not before or bar.edge==edge or not B.CanPlace(bar,edge,bar.size,before)or not B.CanPlace(before,bar.edge,before.size,bar)then return false end
  return 'swap'
 end
 if before==bar then return true end
 local bars=B.DB().bars
 for i,v in ipairs(bars)do if v==bar then table.remove(bars,i);break end end
 bar.edge=edge
 for i,v in ipairs(bars)do if v==before then table.insert(bars,i,bar);return true end end
 bars[#bars+1]=bar
 return true
end
function B.MoveWidget(src,w,dest,anchor,index)
 for i,x in ipairs(src)do
  if x==w then
   table.remove(src,i)
   if src==dest and i<index then index=index-1 end
   w.anchor=anchor
   if src~=dest then B.SetTrack(dest,w,w.track)end
   table.insert(dest,math.max(1,math.min(#dest+1,index)),w)
   return
  end
 end
end
function B.Stacks(db)
 local stacks,insets={},{}
 for _,edge in ipairs(B.edges)do stacks[edge]={};insets[edge]=0 end
 for _,bar in ipairs(db.bars)do
  local edge=bar.edge
  if bar.enabled~=false and stacks[edge]and not stacks[edge][1]and B.sizes[bar.size]then
   stacks[edge][1]=bar
   if bar.reserve~=false then insets[edge]=B.sizes[bar.size]+2 end
  end
 end
 return stacks,insets
end

-- Each measured entry has a preferred width and optionally a smaller variant.
-- Keep the center exact and reclaim the crowded side without touching the other.
local function trim(t)
 while t[1]and t[1].divider do table.remove(t,1)end
 while t[#t]and t[#t].divider do table.remove(t)end
end
local function span(t,gap)
 local s=0
 for i,e in ipairs(t)do s=s+e.width+(i>1 and gap or 0)end
 return s
end
local function shrink(t,limit,gap)
 local missing=span(t,gap)-limit
 if missing<=0 then return end
 for i=#t,1,-1 do
  local e=t[i]
  if e.small and e.width>e.small then
   missing=missing-e.width+e.small;e.width=e.small;e.collapsed=true
   if missing<=0 then break end
  end
 end
end
local function fit(t,limit,gap)
 trim(t)
 shrink(t,limit,gap)
 local overflow
 while #t>0 and span(t,gap)>limit do
  if not overflow then
   overflow={width=math.min(24,limit),more={}}
   t[#t+1]=overflow
  end
  if #t==1 then break end
  local i=#t-1
  if i>1 and t[i].w.id=='menu'then i=i-1 end
  local old=table.remove(t,i)
  if not old.divider and old.w.id~='space'then table.insert(overflow.more,1,old)end
 end
 if overflow then
  while #t>1 and t[#t-1].divider do table.remove(t,#t-1)end
  if #overflow.more==0 then table.remove(t)end
 end
 trim(t)
end
function B.Place(groups,length,gap)
 local a,m,z=groups.left,groups.center,groups.right
 local function demand()return 2*math.max(span(a,gap),span(z,gap))+span(m,gap)+2*gap end
 if demand()>length then gap=math.min(2,gap)end
 local side=math.max(span(a,gap),span(z,gap))
 if demand()>length then shrink(m,math.max(length*.32,length-2*(side+gap)),gap)end
 fit(m,math.max(24,length-2*(math.min(side,math.max(24,length*.25))+gap)),gap)
 local mid=span(m,gap)
 local limit=math.max(1,math.floor((length-mid)/2)-(mid>0 and gap or 0))
 fit(a,limit,gap);fit(z,limit,gap)
 local function place(t,x)
  for _,e in ipairs(t)do e.pos=math.floor(x+.5);x=x+e.width+gap end
 end
 place(a,0);place(m,(length-mid)/2);place(z,length-span(z,gap))
 return groups
end

end)()

;(function()
local E = EpochModsStormscion
local B = E.StormBar
local widgets, order = B.widgets, B.order

local function icon(name) return [[Interface\Icons\]]..name end
local function flag(value) return value==true or value==1 end
local function nonempty(value) return value and value~='' and value or nil end
local function combat() return InCombatLockdown and flag(InCombatLockdown()) end
local function now() return GetTime and GetTime() or 0 end
local function percent(value, maximum)
    return ('%d%%'):format(math.min(100,math.floor(value*100/maximum)))
end
local function fraction(value, maximum) return value..'/'..maximum end
local function join(a,b)
    if a and b and a~=b then return a..' · '..b end
    return a or b
end
local function describe(label,value)
    if label and value then return label..' '..value end
    return label or value
end

local function widget(id,name,texture,value,secondary,choices)
    local entry = {
        name=name, icon=texture, values=choices or {}, defaultValue=value,
        defaultSecondary=secondary,
    }
    widgets[id] = entry
    order[#order+1] = id
    return entry
end

local function coins(amount, exact, plus)
    local n=math.abs(amount)
    local gold=math.floor(n/10000)
    local silver=math.floor(n/100)%100
    local copper=n%100
    local sign=amount<0 and '-' or plus and amount>0 and '+' or ''
    if gold>=1000 and not exact then return sign..('%.1fkg'):format(n/10000000) end
    local parts={}
    if gold>0 then parts[#parts+1]=gold..'g' end
    if silver>0 then parts[#parts+1]=silver..'s' end
    if copper>0 and (exact or #parts==0) then parts[#parts+1]=copper..'c' end
    return sign..(#parts>0 and table.concat(parts,' ') or '0c')
end

local function bagName(id)
    return GetBagName and nonempty(GetBagName(id)) or (id==0 and 'Backpack' or 'Bag '..id)
end
local backpack=[[Interface\Buttons\Button-Backpack-Up]]
local equippedBag=icon('INV_Misc_Bag_10')
local stormBag=icon('INV_Misc_Bag_08')
local function bagIcon(id)
    if id>0 and GetInventoryItemTexture and ContainerIDToInventoryID then
        return GetInventoryItemTexture('player',ContainerIDToInventoryID(id))
    end
    return id==0 and backpack or nil
end

local function bagCounts(tooltip)
    if not GetContainerNumSlots or not GetContainerNumFreeSlots then return end
    local free,total,specialFree,specialTotal=0,0,0,0
    for id=0,NUM_BAG_SLOTS or 4 do
        local size=GetContainerNumSlots(id)
        if size and size>0 then
            local slots,family=GetContainerNumFreeSlots(id)
            if type(slots)~='number' then return end
            if family and family~=0 then
                specialFree,specialTotal=specialFree+slots,specialTotal+size
            else
                free,total=free+slots,total+size
            end
            if tooltip then
                tooltip:AddDoubleLine(bagName(id),fraction(slots,size)..(family and family~=0 and ' specialty free' or ' free'))
            end
        end
    end
    if total>0 then return free,total,specialFree,specialTotal end
end

local function markedJunk()
    local bags=E.Bags
    if not bags or not (bags.IsMarkedVendorJunk or bags.IsMarkedDestroyJunk)
        or not GetContainerItemInfo or not GetContainerItemLink then return end
    local count,value,unknown=0,0,0
    for id=0,NUM_BAG_SLOTS or 4 do
        for slot=1,GetContainerNumSlots(id) or 0 do
            local link=GetContainerItemLink(id,slot)
            local item=link and tonumber(link:match('item:(%d+)'))
            local sale=item and bags.IsMarkedVendorJunk and bags.IsMarkedVendorJunk(item)
            if sale or item and bags.IsMarkedDestroyJunk and bags.IsMarkedDestroyJunk(item) then
                local _,quantity=GetContainerItemInfo(id,slot)
                if quantity then
                    count=count+quantity
                    if sale then
                        local price=GetItemInfo and select(11,GetItemInfo(link))
                        if price then value=value+price*quantity else unknown=unknown+quantity end
                    end
                end
            end
        end
    end
    return count,value,unknown
end

local bags=widget('bags','Bags',backpack,'free','usedTotal',{
    {'free','Free slots'},{'freeTotal','Free / total'},{'usedTotal','Used / total'},{'percent','Percent full'},
})
bags.icons={{backpack,'Backpack'},{equippedBag,'Equipped bag'},{stormBag,'Storm bag'}}
bags.resolveIcon=function(choice)
    if choice~=equippedBag then return choice end
    for id=1,NUM_BAG_SLOTS or 4 do
        local texture=bagIcon(id)
        if texture then return texture end
    end
    return backpack
end
bags.read=function(key,free,total)
    if not total then return end
    if key=='freeTotal' then return fraction(free,total),'Free slots' end
    if key=='usedTotal' then return fraction(total-free,total),'Used slots' end
    if key=='percent' then return percent(total-free,total),'Bags full' end
    return tostring(free),nil,free==1 and '1 slot free' or free..' slots free'
end
bags.data=bagCounts
bags.tooltip=function(tooltip)
    local free,total,specialFree,specialTotal=bagCounts(tooltip)
    if not total then tooltip:AddLine('Bag capacity unavailable'); return end
    tooltip:AddDoubleLine('Usable capacity',fraction(free,total)..' free')
    if specialTotal>0 then tooltip:AddDoubleLine('Specialty storage',fraction(specialFree,specialTotal)..' free') end
    local count,value,unknown=markedJunk()
    if count then
        tooltip:AddDoubleLine('Marked junk',tostring(count))
        if count>0 then tooltip:AddDoubleLine('Known vendor value',coins(value,true)) end
        if unknown>0 then tooltip:AddDoubleLine('Vendor price pending',tostring(unknown)) end
    end
end
bags.available=function() return OpenAllBags~=nil or ToggleBackpack~=nil end
bags.click=function()
    if IsOptionFrameOpen and flag(IsOptionFrameOpen()) then return end
    local unified=E.Bags and E.Bags.Unified
    if unified and unified.open and unified.Close then unified.Close()
    elseif OpenAllBags then OpenAllBags()
    elseif ToggleBackpack then ToggleBackpack() end
end

local function money()
    local session=E.MoneySession
    local amount,gained,spent
    if session then amount,gained,spent=session.Read() end
    if amount==nil and GetMoney then amount=GetMoney() end
    return amount,gained and spent and gained-spent
end
local gold=widget('gold','Gold',[[Interface\MoneyFrame\UI-GoldIcon]],'abbreviated','session',{
    {'exact','Exact coins'},{'abbreviated','Abbreviated'},{'gold','Gold only'},{'session','Session change'},
})
gold.data=money
gold.read=function(key,amount,net)
    if key=='session' then return net and coins(net,false,true),'Session change' end
    if amount==nil then return end
    if key=='gold' then return math.floor(amount/10000)..'g' end
    return coins(amount,key=='exact')
end
gold.tooltip=function(tooltip)
    if E.MoneySession and E.MoneySession.Tooltip(tooltip) then return end
    local amount=money()
    if amount then tooltip:AddDoubleLine('On hand',coins(amount,true))
    else tooltip:AddLine('Money unavailable') end
end
gold.pin=true

local gear=widget('gear','Gear Rack',icon('INV_Chest_Plate04'),'set','queued',{
    {'set','Equipped set'},{'queued','Queued set'},
})
local function rack() return E.GearRack or E.ItemRackIntegration end
local function wornSet()
    local host,runtime=rack(),E.GearRackRuntime
    if not host or not host.AppendMinimapSets or runtime and runtime.active==false then return end
    local pending=host.queuedSet or runtime and runtime.transaction and runtime.transaction.request
    local name=host.minimapSet
    if pending then name=pending.previousSet
    elseif not name and host.GetEquippedSet then name=host.GetEquippedSet() end
    local data=runtime and runtime.Data and runtime.Data()
    local set=name and data and data.sets[name]
    return name,pending and pending.name,set and set.icon
end
gear.data=wornSet
gear.read=function(key,name,pending)
    if key=='queued' then return pending and pending..' (queued)','Gear Rack' end
    if not gear.available() then return end
    return name or 'No set', 'Gear Rack'
end
gear.dynamicIcon=function(_,_,texture) return texture end
gear.icons={{gear.icon,'Gear Rack'}}
gear.available=function()
    local host=rack()
    return host and host.AppendMinimapSets and host.EquipMinimapSet and
        (not host.Available or host.Available()) and (not host.GetSwapProfile or host.GetSwapProfile()) and true
end
local function gearOptions()
    local entries={}
    if gear.available() then rack().AppendMinimapSets(entries) end
    return entries
end
local function gearAction(value)
    local host=rack()
    if not gear.available() then return end
    if value=='gearCancel' then return host.CancelMinimapSet and host.CancelMinimapSet() end
    return host.EquipMinimapSet(value:sub(6))
end
gear.tooltip=function(tooltip)
    local name,pending=wornSet()
    if not gear.available() then tooltip:AddLine('Gear Rack is unavailable'); return end
    tooltip:AddDoubleLine('Equipped set',name or 'No set')
    if pending then tooltip:AddDoubleLine('Queued set',pending) end
    for _,entry in ipairs(gearOptions()) do
        if not entry.heading and entry.value~='gearCancel' and not entry.selected then tooltip:AddLine(entry.label) end
    end
end
gear.click=function(anchor)
    if not anchor or not E.ResourceChoiceMenu then return end
    local options=gearOptions()
    if #options>0 then E.ResourceChoiceMenu(anchor,options,nil,gearAction,true) end
end

local function zones()
    local zone=GetRealZoneText and nonempty(GetRealZoneText()) or GetZoneText and nonempty(GetZoneText())
    local subzone=GetSubZoneText and nonempty(GetSubZoneText())
    if subzone~=zone then return subzone,zone end
    return nil,zone
end
local mapNames={}
local function position()
    if not GetPlayerMapPosition or not GetMapZones or not GetCurrentMapContinent or not GetCurrentMapZone then return end
    if (IsInInstance and flag(IsInInstance())) or
        (GetCurrentMapDungeonLevel and (GetCurrentMapDungeonLevel() or 0)>0) then return end
    local _,zone=zones()
    local continent,index=GetCurrentMapContinent(),GetCurrentMapZone()
    if not zone or not continent or continent<=0 or not index or index<=0 then return end
    -- The legacy coordinates are relative to the currently selected map.
    if not mapNames[continent] then mapNames[continent]={GetMapZones(continent)} end
    if mapNames[continent][index]~=zone then return end
    local x,y=GetPlayerMapPosition('player')
    if type(x)=='number' and type(y)=='number' and x>=0 and y>=0 and x<=1 and y<=1 and (x>0 or y>0) then
        return x*100,y*100,zone
    end
end
local function mapAvailable() return WorldMapFrame and ToggleFrame~=nil end
local function toggleMap() ToggleFrame(WorldMapFrame) end
local zone=widget('zone','Zone',icon('INV_Misc_Map_01'),'both','zone',{
    {'subzone','Subzone'},{'zone','Zone'},{'both','Subzone and zone'},
})
zone.data=zones
zone.read=function(key,subzone,area)
    if key=='zone' then return area end
    if key=='subzone' then return subzone or area end
    return join(subzone,area)
end
zone.available,zone.click=mapAvailable,toggleMap
zone.tooltip=function(tooltip)
    local subzone,area=zones()
    if area then tooltip:AddDoubleLine('Zone',area) end
    if subzone then tooltip:AddDoubleLine('Subzone',subzone) end
    local pvp,ffa,faction
    if GetZonePVPInfo then pvp,ffa,faction=GetZonePVPInfo() end
    if pvp then
        local names={friendly='Friendly',hostile='Hostile',contested='Contested',sanctuary='Sanctuary',arena='Arena',combat='Combat zone'}
        tooltip:AddDoubleLine('Territory',join(names[pvp] or pvp,nonempty(faction)))
    end
    local x,y=position()
    if x then tooltip:AddDoubleLine('Coordinates',('%.2f, %.2f'):format(x,y)) end
    if GetInstanceInfo then
        local name,kind,_,difficulty=GetInstanceInfo()
        if kind and kind~='none' then
            tooltip:AddDoubleLine('Instance',nonempty(name) or kind)
            if nonempty(difficulty) then tooltip:AddDoubleLine('Difficulty',difficulty) end
        end
    end
end

local perf={}
local function memory()
    if not (UpdateAddOnMemoryUsage and GetNumAddOns and GetAddOnInfo and GetAddOnMemoryUsage) then return end
    local time=now()
    if perf.memory and time-perf.memory.time<15 then return perf.memory end
    UpdateAddOnMemoryUsage()
    local total,addons,measured=0,{},false
    for i=1,GetNumAddOns() do
        if not IsAddOnLoaded or flag(IsAddOnLoaded(i)) then
            local name,title=GetAddOnInfo(i)
            local kb=GetAddOnMemoryUsage(i)
            if name and type(kb)=='number' then
                measured=true
                total=total+kb
                addons[#addons+1]={name=nonempty(title) or name,kb=kb}
            end
        end
    end
    table.sort(addons,function(a,b)
        if a.kb==b.kb then return a.name<b.name end
        return a.kb>b.kb
    end)
    perf.memory={total=measured and total or nil,addons=addons,time=time}
    perf.memoryRefresh=false
    return perf.memory
end
local function mib(kb) return ('%.1f MiB'):format(kb/1024) end
local function ms(value) return value and ('%d ms'):format(value) end
local performance=widget('performance','Performance',icon('INV_Gizmo_02'),'combined','latency',{
    {'fps','FPS'},{'latency','Latency'},{'memory','Addon memory'},{'combined','FPS and latency'},
})
performance.read=function(key)
    if key=='memory' then
        perf.memoryOnBar=true
        local sample=memory()
        return sample and sample.total and mib(sample.total),'Addon memory'
    end
    local fps=perf.fps and perf.fps..' FPS'
    local latency=ms(perf.world or perf.home)
    if key=='fps' then return fps,nil,fps and 'Frame rate '..fps end
    if key=='latency' then return latency,'Latency' end
    return join(fps,latency)
end
performance.pin=true
performance.pinAction={label='Diagnostics',icon=performance.icon,click=function()
    if E.OpenDiagnostics and not combat() then E.OpenDiagnostics() end
end}
performance.tooltip=function(tooltip)
    if perf.fps then tooltip:AddDoubleLine('Frame rate',perf.fps..' FPS') end
    if perf.home then tooltip:AddDoubleLine(perf.world and 'Home latency' or 'Latency',ms(perf.home)) end
    if perf.world then tooltip:AddDoubleLine('World latency',ms(perf.world)) end
    if perf.download then tooltip:AddDoubleLine('Download',('%.2f KB/s'):format(perf.download)) end
    if perf.upload then tooltip:AddDoubleLine('Upload',('%.2f KB/s'):format(perf.upload)) end
    if perf.netAt then tooltip:AddDoubleLine('Network sample',('%ds ago'):format(math.max(0,now()-perf.netAt))) end
    local sample=memory()
    if sample and sample.total then
        tooltip:AddDoubleLine('Addon memory',mib(sample.total))
        tooltip:AddDoubleLine('Memory sample',('%ds ago'):format(math.max(0,now()-sample.time)))
        for i=1,math.min(5,#sample.addons) do
            local addon=sample.addons[i]
            tooltip:AddDoubleLine(addon.name,mib(addon.kb))
        end
    else tooltip:AddLine('Addon memory unavailable') end
    if E.OpenDiagnostics then tooltip:AddLine('Diagnostics: /sui diagnostics') end
end

local clocks={}
local function readClocks()
    local localTime=date and date('%H:%M')
    local h,m
    if GetGameTime then h,m=GetGameTime() end
    return localTime,h and m and ('%02d:%02d'):format(h,m)
end
local clock=widget('clock','Clock',icon('INV_Misc_PocketWatch_01'),'local','source',{
    {'local','Local time'},{'realm','Realm time'},{'source','Time source'},
})
clock.read=function(key,_,_,_,_,_,primary)
    if key=='source' then
        if primary=='realm' and clocks.realm then return 'Realm' end
        return primary~='realm' and clocks.localTime and 'Local' or nil
    end
    if key=='realm' then return clocks.realm,'Realm time' end
    return clocks.localTime,'Local time'
end
clock.tooltip=function(tooltip)
    local localTime,realm=readClocks()
    if localTime then tooltip:AddDoubleLine('Local time',localTime) end
    if realm then tooltip:AddDoubleLine('Realm time',realm) end
    if date then tooltip:AddLine(date('%A, %d %B %Y')) end
    if not ToggleCalendar then tooltip:AddLine('Calendar unavailable') end
end
clock.click=function() if ToggleCalendar then ToggleCalendar() end end

local function native(id,name,texture,binding,button,action,argument)
    local launcher=widget(id,name,texture)
    launcher.binding=binding
    launcher.available=function()
        local micro=_G[button]
        return type(_G[action])=='function' and (not micro or not micro.IsEnabled or flag(micro:IsEnabled()))
    end
    launcher.click=function() _G[action](argument) end
    return launcher
end
local menu=widget('menu',MAINMENU_BUTTON or 'Menu',icon('INV_Misc_Gear_01'))
menu.binding='TOGGLEGAMEMENU'
menu.available=function() return GameMenuFrame and ShowUIPanel and HideUIPanel and true end
menu.click=function()
    -- ToggleGameMenu follows Escape and can invoke protected spell/target actions.
    local closing=GameMenuFrame:IsShown()
    if PlaySound then PlaySound(closing and 'igMainMenuQuit' or 'igMainMenuOpen') end
    if closing then HideUIPanel(GameMenuFrame) else ShowUIPanel(GameMenuFrame) end
    if UpdateMicroButtons then UpdateMicroButtons() end
end
local storm=widget('storm','Storm UI',icon('Trade_Engineering'))
storm.available=function() return E.OpenConfig~=nil end
storm.click=function() E.OpenConfig() end

local durability=widget('durability','Durability',icon('Trade_BlackSmithing'),'lowest','damaged',{
    {'lowest','Lowest equipped'},{'damaged','Damaged slots'},
})
local durabilitySlots={
    'INVTYPE_HEAD','INVTYPE_NECK','INVTYPE_SHOULDER','INVTYPE_BODY','INVTYPE_CHEST',
    'INVTYPE_WAIST','INVTYPE_LEGS','INVTYPE_FEET','INVTYPE_WRIST','INVTYPE_HAND',
    'INVTYPE_FINGER','INVTYPE_FINGER','INVTYPE_TRINKET','INVTYPE_TRINKET','INVTYPE_CLOAK',
    'INVTYPE_WEAPONMAINHAND','INVTYPE_WEAPONOFFHAND','INVTYPE_RANGED','INVTYPE_TABARD',
}
local function equippedDamage(tooltip)
    if not GetInventoryItemDurability then return end
    local lowest,damaged=nil,0
    for slot,label in ipairs(durabilitySlots) do
        local current,maximum=GetInventoryItemDurability(slot)
        if current and maximum and maximum>0 then
            lowest=math.min(lowest or 1,current/maximum)
            if current<maximum then
                damaged=damaged+1
                if tooltip then tooltip:AddDoubleLine(_G[label] or ('Slot '..slot),percent(current,maximum)) end
            end
        end
    end
    return lowest,damaged
end
durability.data=equippedDamage
durability.read=function(key,lowest,damaged)
    if not lowest then return end
    if key=='damaged' then return tostring(damaged),'Damaged slots' end
    return percent(lowest,1),'Lowest durability'
end
durability.available=function() return ToggleCharacter~=nil end
durability.click=function() ToggleCharacter('PaperDollFrame') end
durability.tooltip=function(tooltip)
    local lowest,damaged=equippedDamage(tooltip)
    if lowest then
        tooltip:AddDoubleLine('Lowest equipped',percent(lowest,1))
        tooltip:AddDoubleLine('Damaged slots',tostring(damaged))
    else tooltip:AddLine('No equipped durability data') end
    if MerchantFrame and MerchantFrame:IsShown() and CanMerchantRepair and flag(CanMerchantRepair()) and GetRepairAllCost then
        local cost=GetRepairAllCost()
        if type(cost)=='number' then tooltip:AddDoubleLine('Repair estimate',coins(cost,true)) end
    end
end

local function reputationData()
    if GetWatchedFactionInfo then return GetWatchedFactionInfo() end
end
local function standingText(standing)
    return standing and _G['FACTION_STANDING_LABEL'..standing]
end
local function reputationValue(key,name,standing,low,high,current)
    if not name then return end
    if key=='standing' then return standingText(standing),'Standing' end
    if key=='faction' then return name end
    if not (low and high and current) then return name end
    local maximum=high-low
    local progress
    if maximum>0 then progress=percent(math.max(0,current-low),maximum) end
    if key=='progress' then return progress or standingText(standing),'Reputation' end
    return join(name,progress or standingText(standing))
end
local function questDone(value) return value==true or type(value)=='number' and value>0 end
local function readyCount(completed,partial)
    if not completed or partial and completed==0 then return end
    return tostring(completed)..(partial and '+' or '')
end
local function questData(ready,tracked)
    if not (GetNumQuestLogEntries and GetQuestLogTitle) then return end
    local rows,count=GetNumQuestLogEntries()
    if not rows then return end
    local completed,observed=0,0
    for i=1,rows do
        local title,_,_,_,header,_,done=GetQuestLogTitle(i)
        if title and not flag(header) then
            observed=observed+1
            if questDone(done) then
                completed=completed+1
                if ready then ready[#ready+1]=title end
            end
        end
    end
    if tracked and GetNumQuestWatches and GetQuestIndexForWatch then
        for i=1,GetNumQuestWatches() do
            local index=GetQuestIndexForWatch(i)
            local title=index and index>0 and GetQuestLogTitle(index)
            if title then tracked[#tracked+1]=title end
        end
    end
    return count or observed,completed,count and observed<count
end

local xp=widget('xp','Experience',icon('Spell_Arcane_StarFire'),'combined','remaining',{
    {'combined','Level and progress'},{'level','Level'},{'progress','Progress'},{'remaining','Remaining XP'},
})
xp.defaultIconLabel='Character portrait'
xp.icons={{'lettering','XP lettering'},{'sparkle','Sparkle'}}
xp.iconStyle=function(choice)
    if choice=='lettering' or choice=='sparkle' then return choice end
    return 'portrait'
end
local xpSession={}
local function experience()
    local level=UnitLevel and UnitLevel('player')
    local current=UnitXP and UnitXP('player')
    local maximum=UnitXPMax and UnitXPMax('player')
    local cap=GetMaxPlayerLevel and GetMaxPlayerLevel() or MAX_PLAYER_LEVEL
    local capped=level and cap and cap>0 and level>=cap or maximum==0
    if level and current and maximum and maximum>0 and not capped then
        local s=xpSession
        if not s.started or level<s.level or level>s.level+1 then
            s.started,s.gained=now(),0
        elseif level>s.level then s.gained=s.gained+math.max(0,s.maximum-s.current)+current
        elseif current>s.current then s.gained=s.gained+current-s.current end
        s.level,s.current,s.maximum=level,current,maximum
    end
    return level,current,maximum,capped,not capped and GetXPExhaustion and GetXPExhaustion() or 0
end
xp.data=experience
xp.read=function(key,level,current,maximum,capped)
    if not level then return end
    local label='Level '..level
    if key=='level' then return label end
    if capped and key=='combined' then return reputationValue('combined',reputationData()) or label end
    if current==nil or not maximum or maximum<=0 or capped then return end
    if key=='remaining' then return math.max(0,maximum-current)..' XP','Remaining' end
    local progress=percent(current,maximum)
    if key=='progress' then return progress,'Experience' end
    return join(label,progress)
end
xp.pin=true
xp.tooltip=function(tooltip)
    local level,current,maximum,capped,rested=experience()
    if level then tooltip:AddDoubleLine('Level',tostring(level)) end
    if capped then
        tooltip:AddLine('Level cap reached')
        local watched=reputationValue('combined',reputationData())
        if watched then tooltip:AddDoubleLine('Watched reputation',watched) end
        if not watched then tooltip:AddLine('Choose a watched faction in the Reputation tab.') end
    elseif current and maximum and maximum>0 then
        tooltip:AddDoubleLine('Progress',fraction(current,maximum)..' XP')
        tooltip:AddDoubleLine('Remaining',math.max(0,maximum-current)..' XP')
        if GetXPExhaustion then tooltip:AddDoubleLine('Rested',rested..' XP') end
        local _,completed,partial=questData()
        local ready=readyCount(completed,partial)
        if ready then tooltip:AddDoubleLine('Quests ready to hand in',ready) end
        local elapsed=xpSession.started and now()-xpSession.started
        if elapsed and elapsed>=30 then
            tooltip:AddDoubleLine('Observed XP per hour',tostring(math.floor(xpSession.gained*3600/elapsed)))
        end
    end
end

local reputation=widget('reputation','Reputation',icon('INV_Misc_TabardPVP_01'),'combined','standing',{
    {'combined','Faction and progress'},{'faction','Faction'},{'progress','Progress'},{'standing','Standing'},
})
reputation.data,reputation.read=reputationData,reputationValue
reputation.available=durability.available
reputation.click=function() ToggleCharacter('ReputationFrame') end
reputation.tooltip=function(tooltip)
    local name,standing,low,high,current=reputationData()
    if not name then tooltip:AddLine('No watched faction'); return end
    tooltip:AddDoubleLine('Faction',name)
    local label=standingText(standing)
    if label then tooltip:AddDoubleLine('Standing',label) end
    if low and high and current and high>low then
        tooltip:AddDoubleLine('Progress',fraction(math.max(0,current-low),high-low))
        tooltip:AddDoubleLine('Points remaining',tostring(math.max(0,high-current)))
    end
end

local function socialData(guild,tooltip)
    if guild and IsInGuild and not flag(IsInGuild()) then return nil,nil,'No guild' end
    local getCount=guild and GetNumGuildMembers or not guild and GetNumFriends
    local getRow=guild and GetGuildRosterInfo or not guild and GetFriendInfo
    if not getCount then return end
    local count,online,third=getCount()
    if guild and type(third)=='number' then online=third end
    if type(count)~='number' then return end
    if guild and count==0 then return nil,nil,'Guild roster pending' end
    if type(online)=='number' and not tooltip then return online,count end
    if not getRow then return online,count end
    local seen,shown,available=0,0,0
    for i=1,count do
        local name,level,class,area,connected
        if guild then
            local rank,rankIndex,note,officer
            name,rank,rankIndex,level,class,area,note,officer,connected=getRow(i)
        else name,level,class,area,connected=getRow(i) end
        if name then available=available+1 end
        if name and flag(connected) then
            seen=seen+1
            if tooltip and shown<12 then
                local description=join(level and 'Level '..level,nonempty(class))
                tooltip:AddDoubleLine(name,join(description,nonempty(area)) or 'Online')
                shown=shown+1
            end
        end
    end
    if tooltip and seen>shown then tooltip:AddLine(('%d more online'):format(seen-shown)) end
    if type(online)~='number' then online=available==count and seen or nil end
    return online,count
end
local function socialWidget(id,name,texture,isGuild)
    local entry=widget(id,name,texture,'online','total',{{'online','Online'},{'total','Roster size'}})
    entry.data=function() return socialData(isGuild) end
    entry.read=function(key,online,total)
        if key=='total' then return total and tostring(total),'Roster size' end
        return online and tostring(online),name..' online'
    end
    entry.available=function()
        return (ToggleFriendsFrame or not isGuild and ToggleFriendsPanel) and
            (not isGuild or not IsInGuild or flag(IsInGuild())) and true
    end
    entry.click=function()
        if not isGuild and ToggleFriendsPanel then ToggleFriendsPanel()
        else ToggleFriendsFrame(isGuild and 3 or 1) end
    end
    entry.tooltip=function(tooltip)
        local online,total,status=socialData(isGuild,tooltip)
        if online then tooltip:AddDoubleLine('Online',fraction(online,total))
        else tooltip:AddLine(status or 'Roster unavailable') end
    end
end
socialWidget('friends','Friends',icon('INV_Misc_GroupLooking'),false)
socialWidget('guild','Guild',icon('INV_Misc_TabardPVP_04'),true)

local mail=widget('mail','Mail',icon('INV_Letter_15'),'unread',nil,{{'unread','Unread indicator'}})
mail.defaultDisplay='icon'
local emptyMail=icon('INV_Letter_09')
-- Headers only, in memory for this character's current session. No body
-- reads, retrieval requests, or saved mail. Keep both groups represented.
local mailCount,inbox,mailOpen,mailChanged
local maxMessages=8
local function mailText(value,limit,fallback)
    if type(value)~='string' then return fallback end
    value=value:gsub('[%c|]',' '):gsub('%s+',' '):match('^%s*(.-)%s*$')
    if value=='' then return fallback end
    local at=1
    for i=1,limit do
        if at>#value then return value end
        at=at+1
        while at<=#value and value:byte(at)>=128 and value:byte(at)<192 do at=at+1 end
    end
    return value:sub(1,at-1)
end
local function readHeaders(opening)
    if not GetInboxNumItems or not GetInboxHeaderInfo then return end
    local loaded,total=GetInboxNumItems()
    if type(loaded)~='number' or opening and loaded==0 then return end
    local snapshot={unread={},read={},loaded=loaded,total=math.max(loaded,tonumber(total)or 0)}
    local count=0
    for i=1,loaded do
        local _,_,sender,subject,money,cod,days,items,wasRead=GetInboxHeaderInfo(i)
        if not sender and not subject then return end
        local read=flag(wasRead)
        if not read then count=count+1 end
        local rows=read and snapshot.read or snapshot.unread
        if #rows<maxMessages then
            local name=mailText(sender,18,'Unknown sender')
            local title=mailText(subject,25,'No subject')
            local contents
            items=tonumber(items)or (items==true and 1 or 0)
            if items>0 then contents='|T'..equippedBag..':13:13|t '..items end
            if money and money>0 then contents=join(contents,'|cffffd568'..coins(money,true)..'|r') end
            if cod and cod>0 then contents=join(contents,'|cffff9977COD '..coins(cod,true)..'|r') end
            if days and days<1 then contents=join(contents,'|cffffaa77<1d|r') end
            rows[#rows+1]={name..'  |cffacb5c2'..title..'|r',contents or ''}
        end
    end
    snapshot.unreadCount=count
    inbox,mailChanged=snapshot,nil
    mailCount=nil
    if loaded>=snapshot.total then mailCount=count elseif count>0 then mailCount=count..'+' end
end
function B.MailChanged(event)
    if event=='MAIL_CLOSED' then mailOpen=false;return end
    if event=='MAIL_SHOW' then mailOpen=true;readHeaders(true);return end
    if event=='MAIL_INBOX_UPDATE' then
        if mailOpen~=false then readHeaders() end
        return
    end
    mailCount=nil
    mailChanged=true
    if not event then mailOpen=nil end
end
mail.data=function()
    if mailCount~=nil then return mailCount~=0,mailCount end
    if HasNewMail then
        if not flag(HasNewMail()) then return false end
        -- Pending mail only tells us that at least one message exists.
        return true,'1+'
    end
end
mail.dynamicIcon=function(unread) return unread and mail.icon or emptyMail end
mail.badge=function(unread,count) if unread then return tostring(count) end end
mail.read=function(_,unread)
    if unread~=nil then return unread and 'Unread' or 'No new mail',nil,unread and 'Unread mail' or 'No new mail' end
end
mail.pin=true
local function mailGroup(tooltip,rows,limit,label,count,unread)
    if limit==0 then return end
    local texture=unread and mail.icon or emptyMail
    tooltip:AddLine('|T'..texture..':13:13|t '..label..' · '..count,unread and 1 or .65,unread and .82 or .73,unread and .36 or .83)
    for i=1,limit do
        local row=rows[i]
        tooltip:AddDoubleLine(row[1],row[2],unread and 1 or .78,unread and .96 or .84,unread and .82 or .90,.87,.90,.95)
    end
end
mail.tooltip=function(tooltip)
    if mailOpen or MailFrame and MailFrame:IsVisible() then readHeaders(true) end
    local unread,count=mail.data()
    if inbox and inbox.loaded>0 then
        tooltip:AddDoubleLine(mailOpen and not mailChanged and 'Inbox' or 'Last mailbox visit',
            inbox.loaded<inbox.total and fraction(inbox.loaded,inbox.total)..' loaded' or tostring(inbox.total))
        local u=math.min(#inbox.unread,maxMessages-math.min(2,#inbox.read))
        local r=math.min(#inbox.read,maxMessages-u)
        mailGroup(tooltip,inbox.unread,u,'Unread',inbox.unreadCount,true)
        mailGroup(tooltip,inbox.read,r,'Read',inbox.loaded-inbox.unreadCount,false)
        if inbox.total>u+r then tooltip:AddLine((inbox.total-u-r)..' more at the mailbox',.68,.73,.80) end
        if not mailChanged then return end
    end
    if unread==nil then tooltip:AddLine('Mail status unavailable')
    elseif unread then
        tooltip:AddLine('Unread mail · '..count)
        if GetLatestThreeSenders then
            local seen,senders={},{GetLatestThreeSenders()}
            for i=1,3 do
                local name=senders[i]
                if nonempty(name) and not seen[name] then tooltip:AddLine(mailText(name,24,'Unknown sender'));seen[name]=true end
            end
        end
    else tooltip:AddLine('No new mail') end
    if not inbox or unread then tooltip:AddLine('Visit a mailbox for message details.',.70,.75,.82) end
end

local quests=widget('quests','Quests',icon('INV_Misc_Book_09'),'combined','ready',{
    {'combined','In log and ready'},{'count','In log'},{'ready','Ready to hand in'},
})
quests.data=questData
quests.read=function(key,count,completed,partial)
    if not count then return end
    if key=='count' then return tostring(count),'In quest log' end
    local ready=readyCount(completed,partial)
    if key=='ready' then return ready and ready..' ready','Quests' end
    return count..' in log'..(ready and ', '..ready..' ready' or '')
end
quests.available=function() return QuestLogFrame and ToggleFrame~=nil end
quests.click=function() ToggleFrame(QuestLogFrame) end
quests.tooltip=function(tooltip)
    local ready,tracked={},{}
    local count,completed,partial=questData(ready,tracked)
    if not count then tooltip:AddLine('Quest log unavailable'); return end
    tooltip:AddDoubleLine('In log',tostring(count))
    tooltip:AddDoubleLine('Ready to hand in',readyCount(completed,partial) or 'Unavailable')
    if partial then tooltip:AddLine('Expand quest groups for the full ready count.') end
    for _,title in ipairs(ready) do tooltip:AddLine(title) end
    if #tracked>0 then
        tooltip:AddLine('Tracked quests',1,.82,0)
        for _,title in ipairs(tracked) do tooltip:AddLine(title) end
    end
end

local coordinates={}
local coords=widget('coords','Coordinates',icon('INV_Misc_Spyglass_03'),'position','zone',{
    {'position','X, Y'},{'zone','Zone'},
})
coords.read=function(key)
    if key=='zone' then return select(2,zones()) end
    return coordinates.short
end
coords.available,coords.click=mapAvailable,toggleMap
coords.tooltip=function(tooltip)
    local x,y,area=position()
    local _,zoneName=zones()
    if area or zoneName then tooltip:AddDoubleLine('Zone',area or zoneName) end
    if x then tooltip:AddDoubleLine('Position',('%.2f, %.2f'):format(x,y))
    else tooltip:AddLine('Position unavailable for the selected map') end
end

local character=native('character',CHARACTER_BUTTON or 'Character',icon('INV_Misc_Head_Human_01'),'TOGGLECHARACTER0','CharacterMicroButton','ToggleCharacter','PaperDollFrame')
local spells=native('spellbook',SPELLBOOK_ABILITIES_BUTTON or 'Spellbook',icon('INV_Misc_Book_05'),'TOGGLESPELLBOOK','SpellbookMicroButton','ToggleSpellBook',BOOKTYPE_SPELL or 'spell')
local talents=native('talents',TALENTS or 'Talents',icon('Ability_Marksmanship'),'TOGGLETALENTS','TalentMicroButton','ToggleTalentFrame')
local achievements=native('achievements',ACHIEVEMENT_BUTTON or 'Achievements',icon('Achievement_General'),'TOGGLEACHIEVEMENT','AchievementMicroButton','ToggleAchievementFrame')
local questLog=widget('questlog',QUESTLOG_BUTTON or 'Quest Log',quests.icon)
questLog.binding,questLog.available,questLog.click='TOGGLEQUESTLOG',quests.available,quests.click
local social=native('social',SOCIAL_BUTTON or 'Social',widgets.friends.icon,'TOGGLESOCIAL','SocialsMicroButton','ToggleFriendsFrame')
local pvp=native('pvp',PLAYER_V_PLAYER or 'PvP',icon('Achievement_BG_winWSG'),'TOGGLECHARACTER4','PVPMicroButton','TogglePVPFrame')
local dungeon=native('dungeonfinder',DUNGEONS_BUTTON or 'Dungeon Finder',icon('INV_Helmet_08'),'TOGGLELFGPARENT','LFDMicroButton','ToggleLFDParentFrame')
do
    local nativeAvailable,nativeClick=dungeon.available,dungeon.click
    local function epochFinder()
        return type(LFG_Toggle)=='function' and leaveQueueButton and DungeonListScrollFrameChildren
    end
    dungeon.available=function()return not not epochFinder() or nativeAvailable()end
    dungeon.click=function()if epochFinder()then LFG_Toggle()else nativeClick()end end
    dungeon.values={{'both','Role and dungeon'},{'role','Role only'},{'dungeon','Dungeon only'},{'status','Queue status'}}
    dungeon.defaultValue='both'
    local queue={names={},at=-1}
    local function sample(t)
        if t-queue.at<1 then return end
        queue.at=t
        local list=epochFinder()
        local active=list and flag(leaveQueueButton:IsShown())
        local names=queue.names
        for i=#names,1,-1 do names[i]=nil end
        local role
        if active then
            -- The Epoch addon keeps its queue private. Read its selected rows
            -- only during an active search, even with the finder window closed.
            local roles={}
            local selected=type(LFG_ROLE)=='string' and LFG_ROLE or ''
            if selected:find('tank',1,true)then roles[#roles+1]='Tank'end
            if selected:find('healer',1,true)then roles[#roles+1]='Healer'end
            if selected:find('damage',1,true)then roles[#roles+1]='DPS'end
            role=nonempty(table.concat(roles,'/'))
            for _,row in ipairs({list:GetChildren()})do
                local key=row:GetName()
                local check=key and _G[key..'_CheckButton']
                local label=key and _G[key..'Text']
                if check and label and flag(check:GetChecked())then
                    local text=label:GetText()
                    if nonempty(text)then names[#names+1]=text:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')end
                end
            end
            table.sort(names)
        end
        local summary=names[1] and (names[1]..(#names>1 and ' +'..(#names-1)or ''))
        if queue.active~=active or queue.role~=role or queue.summary~=summary then
            queue.active,queue.role,queue.summary=active,role,summary
            return true
        end
    end
    dungeon.sample=sample
    dungeon.read=function(key)
        if not queue.active then return nil end
        if key=='role'then return queue.role or 'Queued'end
        if key=='dungeon'then return queue.summary or 'Queued'end
        if key=='status'then return 'Queued'end
        if queue.role and queue.summary then return queue.role..' · '..queue.summary end
        return queue.summary or queue.role or 'Queued'
    end
    dungeon.tooltip=function(tip)
        if sample(now()) and B.Dirty then B.Dirty('dungeonfinder')end
        if not queue.active then
            if epochFinder()then tip:AddLine('Not queued')end
            return
        end
        tip:AddDoubleLine('Queued',queue.role or '')
        for _,name in ipairs(queue.names)do tip:AddLine(name)end
    end
end
local help=native('help',HELP_BUTTON or 'Help',icon('INV_Misc_QuestionMark'),nil,'HelpMicroButton','ToggleHelpFrame')

local function canClick(entry)
    return entry.click and (not entry.available or entry.available()) and
        (not combat() or entry==bags or entry==gear)
end
local function run(entry,anchor)
    if canClick(entry) then entry.click(anchor) end
end
local function trayRow(label,texture,click)
    return {label=label,icon=texture,click=click}
end
local function actionRow(entry)
    return trayRow(entry.name,entry.icon,function() run(entry) end)
end
local settings=widget('settings',UIOPTIONS_MENU or 'Interface Options',icon('Trade_Engineering'))
settings.available=function() return InterfaceOptionsFrame_Show~=nil end
settings.click=function() InterfaceOptionsFrame_Show() end
local menuEntries={character,spells,talents,achievements,questLog,social,pvp,dungeon,help,settings}

menu.tray=function()
    local options={}
    for _,entry in ipairs(menuEntries) do
        if canClick(entry) then options[#options+1]=actionRow(entry) end
    end
    return options
end
gear.tray=function()
    local rows={}
    for _,entry in ipairs(gearOptions()) do
        local value=entry.value
        if value then
            local label=entry.label..(entry.selected and ' (worn)' or '')
            rows[#rows+1]=trayRow(label,entry.icon or gear.icon,function() gearAction(value) end)
        end
    end
    return rows
end
local function stormShortcut(rows,label,texture,action)
    if action and not combat() then
        rows[#rows+1]=trayRow(label,texture,function()
            if not combat() then action() end
        end)
    end
end
storm.tray=function()
    local rows={}
    stormShortcut(rows,'Arrange frames',coords.icon,E.ToggleMinimapArrangement)
    stormShortcut(rows,'Settings',storm.icon,E.OpenConfig)
    stormShortcut(rows,'Storm UI shortcuts',storm.icon,E.OpenQuickMenu and E.minimapButton and function()
        E.OpenQuickMenu(E.minimapButton,true)
    end)
    stormShortcut(rows,'Nearby targets',icon('Ability_Hunter_EagleEye'),E.Nearby and E.Nearby.ToggleMenu)
    local rolls=E.TextDisplays and E.TextDisplays.Rolls
    stormShortcut(rows,'Loot rolls',[[Interface\Buttons\UI-GroupLoot-Dice-Up]],rolls and rolls.enabled and rolls.Toggle)
    return rows
end
bags.binding='OPENALLBAGS'
quests.binding='TOGGLEQUESTLOG'
zone.binding,coords.binding='TOGGLEWORLDMAP','TOGGLEWORLDMAP'
durability.binding,reputation.binding='TOGGLECHARACTER0','TOGGLECHARACTER2'
widgets.friends.binding='TOGGLEFRIENDSTAB'
widgets.guild.binding='TOGGLEGUILDTAB'

local function isFull(bar) return bar and bar.size=='full' and not bar.dual end
local function horizontal(bar) return not bar or (bar.edge~='LEFT' and bar.edge~='RIGHT') end
local function owner(w)
    local db=B.DB and B.DB()
    for _,bar in ipairs(db and db.bars or {}) do
        for _,row in ipairs(bar.rows or {}) do
            for _,candidate in ipairs(row) do if candidate==w then return bar end end
        end
    end
end
bags.tray=function(w,bar)
    if w.bagTray==false then return end
    bar=bar or owner(w)
    if not bar or bar.size=='compact' or not ToggleBag or not GetContainerNumSlots then return end
    local rows={}
    for id=0,NUM_BAG_SLOTS or 4 do
        local size=GetContainerNumSlots(id)
        if size and size>0 then
            local bag=id
            local free=GetContainerNumFreeSlots and GetContainerNumFreeSlots(id)
            local label=join(bagName(id),free and fraction(free,size)..' free')
            rows[#rows+1]=trayRow(label,bagIcon(id) or backpack,function()
                ToggleBag(bag)
            end)
        end
    end
    local free,total,specialFree,specialTotal=bagCounts()
    if total then rows[#rows+1]=trayRow('Usable bags · '..fraction(free,total)..' free') end
    if specialTotal and specialTotal>0 then
        rows[#rows+1]=trayRow('Specialty bags · '..fraction(specialFree,specialTotal)..' free')
    end
    if total then
        local count,value,unknown=markedJunk()
        if count then
            rows[#rows+1]=trayRow('Marked junk · '..count)
            if count>0 then rows[#rows+1]=trayRow('Known value · '..coins(value,true)) end
            if unknown>0 then rows[#rows+1]=trayRow('Price pending · '..unknown) end
        end
    end
    return rows
end

local function valueKey(entry,key,fallback)
    if key then
        for _,value in ipairs(entry.values) do if value[1]==key then return key end end
    end
    return fallback
end
local function hasLine(value,second)
    if not value or not second then return end
    local lines=' · '..value..' · '
    return lines:find(' · '..second..' · ',1,true) or value:find(', '..second,1,true)
end
function B.ReadData(id,cache)
    local data=widgets[id].data
    if not data then return end
    local values=cache and cache[id]
    if not values then
        if E.CountSample then E.CountSample('barRead') end
        if not cache then return data() end
        values={data()}
        cache[id]=values
    end
    return unpack(values,1,5)
end
-- All meters use the widget snapshot already read for the label. No timers or
-- repeated inventory scans. The second fraction is the end of the rested band.
local function ratio(value,maximum)
    if type(value)=='number' and type(maximum)=='number' and maximum>0 then
        return math.min(1,math.max(0,value/maximum))
    end
end
reputation.progress=function(name,standing,low,high,current)
    if not name or not current or not low or not high then return end
    local amount=ratio(current-low,high-low)
    if standing==8 then amount=1 end
    return amount,nil,standing and standing<4 and 'hostile' or 'reputation'
end
xp.progress=function(_,current,maximum,capped,rested,cache)
    if capped then return reputation.progress(B.ReadData('reputation',cache)) end
    local amount=ratio(current,maximum)
    if not amount then return end
    return amount,rested and rested>0 and ratio(current+rested,maximum) or nil,'xp'
end
bags.progress=function(free,total)
    local amount=free and total and ratio(total-free,total)
    return amount,nil,amount and amount>=.9 and 'warning' or 'bags'
end
durability.progress=function(lowest)
    return ratio(lowest,1),nil,lowest and lowest<.2 and 'warning' or 'durability'
end
quests.progress=function(total,completed,partial)
    if not partial then return ratio(completed,total),nil,'quests' end
end
function B.ReadProgress(w,cache)
    local widget=widgets[w.id]
    if not widget or not widget.progress then return end
    local a,b,c,d,e=B.ReadData(w.id,cache)
    return widget.progress(a,b,c,d,e,cache)
end
function B.Read(w,bar,cache)
    local entry=widgets[w.id]
    if not entry then return end
    if w.id=='dungeonfinder' and not cache and dungeon.sample(now()) and B.Dirty then B.Dirty(w.id)end
    local full=isFull(bar)
    local key=valueKey(entry,w.value,entry.defaultValue)
    local a,b,c,d,e
    if entry.data then a,b,c,d,e=B.ReadData(w.id,cache)
    elseif entry.read and E.CountSample then E.CountSample('barRead') end
    local value,descriptor,description
    if entry.read then value,descriptor,description=entry.read(key,a,b,c,d,e,key) end
    local style=entry.iconStyle and entry.iconStyle(w.icon)
    local texture=not style and nonempty(w.icon)
    if texture and entry.resolveIcon then texture=entry.resolveIcon(texture) end
    if not texture and entry.dynamicIcon then texture=entry.dynamicIcon(a,b,c,d,e) end
    local label=nonempty(w.label)
    if label then description=describe(label,value)
    elseif not description then description=describe(descriptor,value) end
    local display=w.display or bar and bar.display
    if display=='label' then description=label or entry.name end
    local second
    if full and horizontal(bar) and entry.read and w.secondary~='none' then
        local secondary=valueKey(entry,w.secondary,entry.defaultSecondary)
        if secondary and secondary~=key then second=entry.read(secondary,a,b,c,d,e,key) end
        if hasLine(value,second) then second=nil end
    end
    return texture or entry.icon,value,second,description or label or entry.name,entry.badge and entry.badge(a,b),style
end

function B.Click(w,anchor)
    local entry=widgets[w.id]
    if not entry then return end
    if entry.pin then return false end
    run(entry,anchor)
    return true
end

function B.Tray(w,bar)
    local entry=widgets[w.id]
    local rows=entry and entry.tray and entry.tray(w,bar)
    if rows and #rows>0 then return rows end
end

function B.Tooltip(w,tooltip)
    local entry=widgets[w.id]
    if not entry then return end
    tooltip:SetText(entry.name)
    if entry.tooltip then entry.tooltip(tooltip) end
    if w.value and entry.read then
        local _,value=B.Read(w)
        if value then tooltip:AddDoubleLine('Selected value',value) end
    end
    local binding=entry.binding and GetBindingKey and GetBindingKey(entry.binding)
    if binding then
        tooltip:AddDoubleLine('Binding',GetBindingText and GetBindingText(binding,'KEY_') or binding)
    end
    if entry.click and entry.available and not entry.available() then tooltip:AddLine('Shortcut unavailable')
    elseif entry.click and combat() and not canClick(entry) then tooltip:AddLine('Available after combat') end
end

local samplers={dungeonfinder=dungeon.sample}
function samplers.performance(time)
    local changed=false
    if not perf.fpsAt or time-perf.fpsAt>=1 then
        local fps=GetFramerate and GetFramerate()
        fps=fps and math.floor(fps+.5)
        changed=fps~=perf.fps
        perf.fps,perf.fpsAt=fps,time
    end
    if GetNetStats and (not perf.netAt or time-perf.netAt>=5) then
        local download,upload,home,world=GetNetStats()
        changed=changed or home~=perf.home or world~=perf.world
        perf.download,perf.upload,perf.home,perf.world,perf.netAt=download,upload,home,world,time
    end
    if perf.memoryOnBar and perf.memory and not perf.memoryRefresh and time-perf.memory.time>=15 then
        perf.memoryRefresh,changed=true,true
    end
    return changed
end
function samplers.clock(time)
    if clocks.at and time-clocks.at<1 then return end
    local localTime,realm=readClocks()
    local changed=localTime~=clocks.localTime or realm~=clocks.realm
    clocks.localTime,clocks.realm,clocks.at=localTime,realm,time
    return changed
end
function samplers.coords(time)
    if coordinates.at and time-coordinates.at<.25 then return end
    local x,y,area=position()
    local short=x and ('%.1f, %.1f'):format(x,y)
    local changed=short~=coordinates.short or area~=coordinates.zone
    coordinates.short,coordinates.zone,coordinates.at=short,area,time
    return changed
end
function B.PrimeSample(id)
    local sample=samplers[id]
    if sample then sample(now())end
end
function B.Sample(activeIds,time)
    time=time or now()
    if not activeIds.performance then perf.memoryOnBar=false end
    for id,sample in pairs(samplers)do
        if activeIds[id] and sample(time) and B.Dirty then B.Dirty(id)end
    end
end

end)()

;(function()
-- Bounded, data-only layout records. No functions, paths or arbitrary keys from chat.
local B=EpochModsStormscion.StormBar
local barFields={'edge','size','enabled','dual','theme','art','opacity','gap','combat','hover','reserve','display','intensity'}
local tileFields={
 ['1']={'id','anchor','display','value','secondary','label','icon','width','bagTray'},
 ['2']={'id','anchor','display','value','secondary','label','icon','width','bagTray','hidden','lowOnly'},
 ['3']={'id','anchor','display','value','secondary','label','icon','width','bagTray','hidden','lowOnly','track'},
}
local function allowed(s)
 local t={}
 for v in s:gmatch('%S+')do t[v]=true end
 return t
end
local enums={edge=allowed('TOP BOTTOM LEFT RIGHT'),size=allowed('compact normal full'),theme=allowed('storm native glass clear laurel atlas rock parchment marble tooltip'),
 art=allowed('none gryphon stone steel wood silver dwarf lion'),display=allowed('icon iconValue iconText value text label'),
 track=allowed('line fill barLine barFill'),anchor=allowed('left center right')}
local numbers={opacity=1,intensity=1,gap=128,width=128}
local function encode(t,fields)
 local parts={}
 for i,k in ipairs(fields)do
  local v=t[k]
  if v==nil then parts[i]=''
  elseif type(v)=='boolean'then parts[i]=v and '1'or'0'
  else parts[i]=tostring(v):gsub('[^%w_%-%.]',function(c)return ('%%%02X'):format(c:byte())end)end
 end
 return table.concat(parts,',')
end
function B.ExportBars(bars)
 local version='2'
 for _,bar in ipairs(bars)do
  for _,row in ipairs(bar.rows)do
   for _,w in ipairs(row)do if w.track then version='3';break end end
  end
 end
 local out={version}
 for _,bar in ipairs(bars)do
  out[#out+1]='b'..encode(bar,barFields)
  for ri=1,2 do
   for _,w in ipairs(bar.rows[ri]or{})do out[#out+1]=ri..encode(w,tileFields[version])end
  end
 end
 return table.concat(out,':')
end
local function includes(options,key)
 for _,opt in ipairs(options or{})do if opt[1]==key then return true end end
end
local function decode(body,fields)
 local t,i={},0
 for s in (body..','):gmatch('(.-),')do
  i=i+1
  local k=fields[i]
  if not k or #s>384 then return end
  if s~=''then
   local v=s:gsub('%%(%x%x)',function(x)return string.char(tonumber(x,16))end)
   if enums[k]then
    if not enums[k][v]then return end
   elseif numbers[k]then
    v=tonumber(v)
    if not v or not(v>=0 and v<=numbers[k])then return end
   elseif k=='id'then
    if not B.widgets[v]and v~='space'and v~='divider'then return end
   elseif k=='label'then
    if #v>128 or v:find('[%c|]')then return end
   elseif k=='icon'or k=='secondary'or k=='value'then
    local entry=B.widgets[t.id]
    if not entry or not (k=='secondary'and v=='none'or includes(k=='icon'and entry.icons or entry.values,v))then return end
   else
    if v=='1'or v=='0'then v=v=='1'
    elseif k~='combat'or v~='dim'then return end
   end
   t[k]=v
  end
 end
 if i==#fields then return t end
end
function B.ImportBars(token)
 if type(token)~='string'or #token>65536 then return end
 local fields=tileFields[token:sub(1,1)]
 if not fields then return end
 if #token==1 then return {}end
 if token:sub(2,2)~=':'or token:find('::',1,true)or token:sub(-1)==':'then return end
 local bars,bar,wide={},nil,nil
 for item in token:sub(3):gmatch('[^:]+')do
  local first=item:sub(1,1)
  if first=='b'then
   bar=decode(item:sub(2),barFields)
   if not bar or not bar.edge or not bar.size or #bars>=32 then return end
   if not B.CanPlace(bar,bar.edge,bar.size,nil,bars)then return end
   wide=nil;bar.rows={{},{}};bars[#bars+1]=bar
  elseif bar and (first=='1'or first=='2')then
   local row=bar.rows[tonumber(first)]
   local w=decode(item:sub(2),fields)
   if not w or not w.id or not w.anchor or #row>=64 then return end
   if w.track then
    if not B.widgets[w.id]or not B.widgets[w.id].progress then return end
    if B.BarTrack(w.track)then if wide then return end;wide=true end
   end
   row[#row+1]=w
  else return end
 end
 return B.NormalizeBars(bars)
end

end)()

;(function()
-- Reserve screen space through known layout roots and keep the owners' anchors.
do
local E=EpochModsStormscion
local B=E.StormBar
local roots={
 'PlayerFrame','TargetFrame','FocusFrame','PartyMemberFrame1','PartyMemberFrame2','PartyMemberFrame3','PartyMemberFrame4',
 'StormUIGroupParty','StormUIGroupRaid','StormUIGroupSolo','StormUIGroupTanks',
 'EpochModsPlayerAurasBuffs','EpochModsPlayerAurasDebuffs','BuffFrame',
 'MinimapCluster','Minimap','WatchFrame','QuestTimerFrame','ChatFrame1',
 'MainMenuBar','PetActionBarFrame','ShapeshiftBarFrame','PossessBarFrame','VehicleMenuBar',
 'MultiBarBottomLeft','MultiBarBottomRight','MultiBarRight','MultiBarLeft',
 'StormUIUnifiedBags','StormUIUnifiedBank','BankFrame',
}
-- The action layout creates unnamed hosts. Identify them from their actual
-- button anchors and the backdrop installed by makeState.
local actionRoots={
 {'main','ActionButton1','MainMenuBar'}, {'bottomLeft','MultiBarBottomLeftButton1','MultiBarBottomLeft'},
 {'bottomRight','MultiBarBottomRightButton1','MultiBarBottomRight'},
 {'right','MultiBarRightButton1','MultiBarRight'}, {'right2','MultiBarLeftButton1','MultiBarLeft'},
 {'pet','PetActionButton1','PetActionBarFrame'}, {'stance','ShapeshiftButton1','ShapeshiftBarFrame'},
 {'possess','PossessButton1','PossessBarFrame'}, {'vehicle','VehicleMenuBar','VehicleMenuBar'},
 {'menu','CharacterMicroButton','StormUIUtilityTray'}, {'bags','MainMenuBarBackpackButton','MABagButtonsMover'},
}
for page=2,6 do
 actionRoots[#actionRoots+1]={'page'..page,'StormUIActionPage'..page..'Button1','StormUIActionPage'..page}
end
local bagName='StormUIBackpackAnchor'
local meterName='StormUICombatMeter'
local window={BankFrame=true,StormUIUnifiedBags=true,StormUIUnifiedBank=true}
local legacyMover={MainMenuBar='MAMainActionBar',StormUIUtilityTray='MAMicroButtonsMover'}
local edges={'TOP','BOTTOM','LEFT','RIGHT'}
local names,seenNames={},{}
local function addName(name)
 if not seenNames[name]then names[#names+1]=name;seenNames[name]=true end
end
for _,name in ipairs(roots)do addName(name)end
for _,entry in ipairs(actionRoots)do addName(entry[3])end
addName(bagName);addName(meterName)
B.EdgeNames=names

local positions,shortcuts={},{}
local observed=setmetatable({},{__mode='k'})
local visibilityHooks=setmetatable({},{__mode='k'})
local breathingRoom,zoneReadable,bagLauncher,menuLauncher
local mutating,queued,bagDrag,needsRegen
local driver=CreateFrame('Frame')
local function flag(value)return value==true or value==1 end
local function combat()return InCombatLockdown and flag(InCombatLockdown())end
local function protected(frame)return frame and frame.IsProtected and flag(frame:IsProtected())end
local function legacyOwns(name)
 local native=E.NativeLayout
 if not (native and native.LegacyOwns)then return end
 local alias=legacyMover[name]
 return native.LegacyOwns(name)or alias and native.LegacyOwns(alias)
end
local function editing()
 local setup=E.Setup
 return B.Editing and B.Editing() or setup and setup.layoutEditing
end
local function visible(frame)
 return frame and frame.IsVisible and flag(frame:IsVisible())
end
local function anchorFrame(frame,relative)
 if type(relative)=='string'then return _G[relative]end
 return relative or frame:GetParent()
end
local function points(frame)
 local result={}
 for i=1,frame:GetNumPoints()do result[i]={frame:GetPoint(i)}end
 return result
end
local function offsetPoint(frame,point,x,y)
 frame:SetPoint(point[1],point[2],point[3],(point[4]or 0)+x,(point[5]or 0)+y)
end
local function samePoint(current,base,x,y)
 return current[1]==base[1] and current[2]==base[2] and current[3]==base[3]
  and math.abs((current[4]or 0)-(base[4]or 0)-x)<.001
  and math.abs((current[5]or 0)-(base[5]or 0)-y)<.001
end
local function restorePosition(frame,state)
 -- Owners can republish one point at a time. Release only our surviving offsets.
 for i=1,frame:GetNumPoints()do
  local current={frame:GetPoint(i)}
  local base=state.base[current[1]]
  if base and samePoint(current,base,state.x,state.y)then frame:SetPoint(unpack(base,1,5))end
 end
end
function B.ReleaseEdgePositions()
 if combat()or mutating then return end
 mutating=true
 for frame,state in pairs(positions)do
  restorePosition(frame,state)
  positions[frame]=nil
 end
 mutating=nil
end
local function translate(frame,name,x,y)
 if math.abs(x)<.001 and math.abs(y)<.001 then return end
 local anchors=points(frame)
 if #anchors==0 then return end
 local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
 local state={base={},x=x/scale,y=y/scale,name=name}
 positions[frame]=state
 for _,point in ipairs(anchors)do
  state.base[point[1]]=point
  offsetPoint(frame,point,state.x,state.y)
 end
end
local function fitAxis(low,high,usableLow,usableHigh,reserveLow,reserveHigh,keepHigh)
 if (not reserveLow or low>=usableLow)and (not reserveHigh or high<=usableHigh)then return 0 end
 if high-low>usableHigh-usableLow then
  -- Inventory windows have their close controls in the upper-right corner.
  if keepHigh then
   local safeHigh=usableLow+math.min(32,usableHigh-usableLow)
   return math.min(usableHigh-high,math.max(safeHigh-high,0))
  end
  return 0
 end
 return math.max(usableLow-low,math.min(0,usableHigh-high))
end
local function usableRect(insets)
 local l,r,b,t=E.FrameRectInUI(UIParent)
 if not l then return end
 l,r,b,t=l+insets.LEFT,r-insets.RIGHT,b+insets.BOTTOM,t-insets.TOP
 if l<r and b<t then return {l,r,b,t}end
end
local function correction(rect,l,r,b,t,keepHigh)
 if not l then return 0,0 end
 return fitAxis(l,r,rect[1],rect[2],breathingRoom.LEFT>0,breathingRoom.RIGHT>0,keepHigh),
  fitAxis(b,t,rect[3],rect[4],breathingRoom.BOTTOM>0,breathingRoom.TOP>0,keepHigh)
end
function B.MovedFrames()
 local labels={}
 for _,state in pairs(positions)do
  labels[#labels+1]=state.name
 end
 table.sort(labels)
 return labels
end
local function observe(frame,dimensions)
 if not frame or observed[frame]then return end
 observed[frame]=true
 if hooksecurefunc and frame.SetPoint then
  hooksecurefunc(frame,'SetPoint',function()B.QueueEdges()end)
  hooksecurefunc(frame,'ClearAllPoints',function()B.QueueEdges()end)
  if dimensions and frame.SetScale then hooksecurefunc(frame,'SetScale',function()B.QueueEdges()end)end
 end
 if frame.HookScript then
  frame:HookScript('OnShow',function()B.QueueEdges()end)
  frame:HookScript('OnHide',function()B.QueueEdges()end)
  if dimensions then frame:HookScript('OnSizeChanged',function()B.QueueEdges()end)end
 end
end
local function watchBagDrag(frame)
 if bagDrag or not hooksecurefunc or not frame or not frame.StartMoving or not frame.StopMovingOrSizing then return end
 bagDrag={frame=frame}
 hooksecurefunc(frame,'StartMoving',function(self)
  if self.movingBag then
   bagDrag.offset=positions[self]
   positions[self]=nil
  end
 end)
 hooksecurefunc(frame,'StopMovingOrSizing',function(self)
  local offset=bagDrag.offset
  bagDrag.offset=nil
  if self.movingBag and offset and (not combat()or not protected(self))then
   -- StartMoving has adopted screen anchors. Convert the drop back to the
   -- bag owner's coordinate space before its drag-stop handler saves it.
   mutating=true
   for _,point in ipairs(points(self))do offsetPoint(self,point,-offset.x,-offset.y)end
   mutating=nil
  end
  B.QueueEdges()
 end)
end
local function actionHost(button)
 if not button then return end
 local point,relative,edge=button:GetPoint(1)
 if point~='CENTER'or edge~='TOPLEFT'then return end
 local host=anchorFrame(button,relative)
 local tray=host and host==StormUIUtilityTray and host
 if tray then host=tray:GetParent()end
 if not host or host:GetName()or host:GetParent()~=UIParent or not host.GetBackdrop then return end
 local backdrop=host:GetBackdrop()
 if backdrop and backdrop.bgFile==[[Interface\Buttons\WHITE8X8]]
  and backdrop.edgeFile==[[Interface\Tooltips\UI-Tooltip-Border]] and backdrop.edgeSize==8 then return host,tray end
end
local function layoutRoots(rect,ignore)
 local candidates,ordered={},{}
 local function add(name,frame,allowHidden)
  if not frame then return end
  observe(frame,true)
  if candidates[frame]or ignore[name]or legacyOwns(name)or not (allowHidden or visible(frame))then return end
  candidates[frame]=name
  ordered[#ordered+1]=frame
 end
 local I=E.Interface
 local pages=I and I.ActionPages
 local map=I and I.Minimap
 local customMap=map and map.LayoutSettings and map.LayoutSettings()
 local mapMoving=map and map.IsMoving and map.IsMoving()
 local skip={}
 for _,entry in ipairs(actionRoots)do
  local id,buttonName,name=unpack(entry)
  local button=_G[buttonName]
  observe(button)
  local host=actionHost(button)
  if not host and pages and pages.pages and id:sub(1,4)=='page'then host=pages.pages[tonumber(id:sub(5))]end
  if I and I.IsActionBarEditing and I.IsActionBarEditing(id)then skip[name]=true
  elseif host then add(name,host)end
 end
 if pages and not skip.MainMenuBar then add('MainMenuBar',pages.prowlFrame)end
 for _,name in ipairs(roots)do
  if not skip[name] and (name~='MinimapCluster'or not customMap)
   and (name~='Minimap'or customMap and not mapMoving)
   and (name~='StormUIUnifiedBags'or not (StormUIUnifiedBags and StormUIUnifiedBags.movingBag))then
   add(name,_G[name],name=='Minimap' and map and map.IsHidden and map.IsHidden())
  end
 end
 watchBagDrag(StormUIUnifiedBags)
 add(meterName,E.CombatMeter and E.CombatMeter.view)
 local visited={}
 local function place(frame)
  if not frame or frame==UIParent or visited[frame] then return end
  visited[frame]=true
  if frame.GetNumPoints then
   for i=1,frame:GetNumPoints()do
    local _,relative=frame:GetPoint(i)
    place(anchorFrame(frame,relative))
   end
  end
  local name=candidates[frame]
  if name then
   local l,r,b,t=E.FrameRectInUI(frame)
   if name=='Minimap' and t and breathingRoom.TOP>0 then
    t=t+((MinimapBorderTop and MinimapBorderTop:IsShown())and 24 or 6)
   end
   translate(frame,name,correction(rect,l,r,b,t,window[name]))
  end
 end
 for _,frame in ipairs(ordered)do place(frame)end
end
local function layoutBags(rect,ignore)
 if ignore[bagName]or legacyOwns(bagName)then return end
 local columns,owners,bounds={},{},{}
 for _,name in ipairs(ContainerFrame1 and ContainerFrame1.bags or {})do
  local frame=_G[name]
  observe(frame,true)
  if visible(frame)and frame:GetNumPoints()==1 and not legacyOwns(name)then
   local point,relative,edge=frame:GetPoint(1)
   local anchor=anchorFrame(frame,relative)
   local group
   if point=='BOTTOMRIGHT'and edge=='BOTTOMRIGHT'and (anchor==UIParent or anchor==_G[bagName])then
    group=anchor
    columns[frame]=group
   elseif point=='BOTTOMRIGHT'and edge=='TOPRIGHT'then group=owners[anchor]end
   if group then
    owners[frame]=group
    local l,r,b,t=E.FrameRectInUI(frame)
    local current=bounds[group]
    if l then
     if current then
      current[1],current[2]=math.min(l,current[1]),math.max(r,current[2])
      current[3],current[4]=math.min(b,current[3]),math.max(t,current[4])
     else bounds[group]={l,r,b,t}end
    end
   end
  end
 end
 for frame,group in pairs(columns)do
  if bounds[group]then translate(frame,bagName,correction(rect,unpack(bounds[group])))end
 end
end

local function canHide(frame)
 if not frame or not frame.IsProtected or protected(frame)then return false end
 if frame.GetChildren then
  for _,child in ipairs({frame:GetChildren()})do
   if not canHide(child)then return false end
  end
 end
 return true
end
local function setShortcut(frame,hidden)
 local state=shortcuts[frame]
 if hidden and not state then
  if not hooksecurefunc or not canHide(frame)then return end
  state={shown=flag(frame:IsShown())}
  shortcuts[frame]=state
  if not visibilityHooks[frame]then
   visibilityHooks[frame]=true
   hooksecurefunc(frame,'Show',function(self)
    local current=shortcuts[self]
    if not current or current.applying or not canHide(self)then return end
    current.shown,current.applying=true,true
    self:Hide()
    current.applying=nil
   end)
   hooksecurefunc(frame,'Hide',function(self)
    local current=shortcuts[self]
    if current and not current.applying then current.shown=false end
   end)
  end
  state.applying=true
  frame:Hide()
  state.applying=nil
 elseif not hidden and state and (not combat()or canHide(frame))then
  shortcuts[frame]=nil
  if state.shown then frame:Show()end
 end
end
function B.HasBagBinding()
 if not GetBindingKey then return end
 local all,allAlt=GetBindingKey('OPENALLBAGS')
 local pack,packAlt=GetBindingKey('TOGGLEBACKPACK')
 return all and all~='' or allAlt and allAlt~='' or pack and pack~='' or packAlt and packAlt~=''
end
local pending={}
local function settings()return E.Settings and E.Settings('stormbar')or B.DB()end
-- Use the last rendered tiles, not the saved rows. Overflow, collapse and
-- hover visibility can all change without a settings edit.
function B.ReplacementState(key)
 local db=settings()
 local zone=key=='replaceZone'
 local bags=key=='hideBags'
 local saved=zone and db[key]~=false or db[key]==true
 local destination=zone and 'zone'or bags and 'bags'or 'menu'
 local reason,target
 if not db.enabled then
  reason,destination='Enable StormBar first.','customize'
 elseif zone then
  local map=E.Interface and E.Interface.Minimap
  if not zoneReadable then reason='Needs readable Zone text on a top or bottom bar.'
  elseif not (map and map.SetStormBarZoneReplacement and MinimapZoneText and MinimapBorderTop)
   or protected(MinimapZoneText)or protected(MinimapBorderTop)
   or protected(MinimapZoneText:GetParent())or protected(MinimapBorderTop:GetParent())then
   reason,destination='Minimap title unavailable or protected.',nil
  end
 else
  local launcher=bags and bagLauncher or not bags and menuLauncher
  local widget=B.widgets and B.widgets[destination]
  if widget and widget.available and not widget.available()then launcher=false end
  local name=bags and 'MainMenuBarBackpackButton'or 'MainMenuMicroButton'
  target=_G[name]
  if not bags then
   local host,tray=actionHost(target)
   if tray then target=host end
  end
  if not launcher and not (bags and B.HasBagBinding())then
   reason=bags and 'Bind a bag key or show Bags on a persistent bar.'or 'Needs a visible, usable Menu on a persistent bar.'
  elseif legacyOwns(bags and 'MABagButtonsMover'or 'MAMicroButtonsMover')or legacyOwns(name)then
   reason,destination='Another layout owns this control.',nil
  elseif not hooksecurefunc or not canHide(target)then
   reason,destination='Native control unavailable or protected.',nil
  elseif UnitHasVehicleUI and flag(UnitHasVehicleUI('player'))then
   reason,destination='Paused in a vehicle.',nil
  elseif editing()then
   reason,destination='Paused while arranging frames.',nil
  end
 end
 local eligible=not reason and breathingRoom~=nil
 if not reason and not eligible then reason='Waiting for StormBar layout.' end
 local queued=pending[key]~=nil and combat()
 local applied=saved
 if queued then applied=pending[key]end
 local paused=not zone and combat() and 'Applies after combat.'
 local effective=eligible and applied and not paused
 local status=queued and 'Applies after combat.'or reason or paused or nil
 return {saved=saved,eligible=eligible,effective=effective,queued=queued,target=target,
  reason=status,destination=reason and destination,
  status=status or (effective and 'On'or 'Off')}
end
local function notify()
 if B.RefreshReplacementControls then B.RefreshReplacementControls()end
end
local function applyReplacements(db)
 local bag,menu
 if db and db.hideBags then
  local state=B.ReplacementState('hideBags')
  if state.effective then bag=state.target end
 end
 if db and db.hideMenu then
  local state=B.ReplacementState('hideMenu')
  if state.effective then observe(MainMenuMicroButton);menu=state.target end
 end
 for frame in pairs(shortcuts)do if frame~=bag and frame~=menu then setShortcut(frame,false)end end
 if bag then setShortcut(bag,true)end
 if menu then setShortcut(menu,true)end
end
local function apply()
 if mutating then return end
 local db=breathingRoom and B.DB()
 db=db and db.enabled and db or nil
 mutating=true
 -- Arrange mode releases frame positions, but a visible location still
 -- replaces the native title. Keep the minimap launcher independent.
 local map=E.Interface and E.Interface.Minimap
 if map and map.SetStormBarZoneReplacement then map.SetStormBarZoneReplacement(db and B.ReplacementState('replaceZone').effective)end
 if editing()then db=nil end
 applyReplacements(db)
 mutating=nil
 notify()
 if combat()then needsRegen=true;return end
 needsRegen=nil
 B.ReleaseEdgePositions()
 if not db or not E.FrameRectInUI then return end
 if breathingRoom.TOP==0 and breathingRoom.BOTTOM==0 and breathingRoom.LEFT==0 and breathingRoom.RIGHT==0 then return end
 local rect=usableRect(breathingRoom)
 if not rect then return end
 mutating=true
 local ignore=db.ignore or {}
 layoutRoots(rect,ignore)
 layoutBags(rect,ignore)
 mutating=nil
end
local function flush()
 driver:SetScript('OnUpdate',nil)
 queued=nil
 apply()
end
function B.SetReplacement(key,value)
 local state=B.ReplacementState(key)
 if value and not state.eligible then notify();return false,state.reason end
 if value==state.saved then return true end
 settings()[key]=value
 if combat()then
  if pending[key]==nil then pending[key]=state.saved else pending[key]=nil end
  needsRegen=true
  notify()
 else flush()end
 return true
end
function B.QueueEdges()
 if not breathingRoom or queued or mutating then return end
 if combat()then needsRegen=true;return end
 queued=true
 driver:SetScript('OnUpdate',flush)
end
function B.RestoreEdges()
 breathingRoom,zoneReadable,bagLauncher,menuLauncher=nil,nil,nil,nil
 flush()
end
function B.ApplyEdges(insets,readable,bags,menu)
 if not B.DB().enabled then B.RestoreEdges();return end
 breathingRoom={}
 for _,edge in ipairs(edges)do
  local value=insets and insets[edge]
  breathingRoom[edge]=type(value)=='number'and value>=0 and value<math.huge and value or 0
 end
 zoneReadable,bagLauncher,menuLauncher=readable,bags,menu
 flush()
end
for _,event in ipairs({
 'PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED','DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED',
 'ADDON_LOADED','UNIT_ENTERED_VEHICLE','UNIT_EXITED_VEHICLE','BANKFRAME_OPENED','BANKFRAME_CLOSED',
 -- Item counts update the Bags widget. Bag resize/show/anchor hooks handle geometry.
 'BAG_OPEN','BAG_CLOSED','UPDATE_BINDINGS','ZONE_CHANGED','ZONE_CHANGED_INDOORS','ZONE_CHANGED_NEW_AREA',
})do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_REGEN_ENABLED'then
  for key in pairs(pending)do pending[key]=nil end
  if needsRegen then
   if breathingRoom then B.QueueEdges()else apply()end
  elseif breathingRoom then
   mutating=true
   applyReplacements(not editing() and B.DB())
   mutating=nil
   notify()
  end
 elseif event=='PLAYER_REGEN_DISABLED'then
  -- Shortcut availability changes in combat, but opacity never changes geometry.
  if next(shortcuts)then
   mutating=true
   applyReplacements(nil)
   mutating=nil
  end
  notify()
 elseif event=='UPDATE_BINDINGS'or (event=='UNIT_ENTERED_VEHICLE'or event=='UNIT_EXITED_VEHICLE')and unit=='player'then
  if breathingRoom and not combat()then
   mutating=true
   applyReplacements(not editing() and B.DB())
   mutating=nil
  end
  notify()
  if event~='UPDATE_BINDINGS'then B.QueueEdges()end
 elseif (event~='UNIT_ENTERED_VEHICLE'and event~='UNIT_EXITED_VEHICLE')or unit=='player'then
  B.QueueEdges()
 end
end)
end

end)()

;(function()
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

end)()

;(function()
local E=EpochModsStormscion
local B,C=E.StormBar,E.CPA
local white=[[Interface\Buttons\WHITE8X8]]
local media=[[Interface\AddOns\EpochModsStormscion\Media\StormBar\]]
local panels,handles={},{}
B.panels=panels
local anchors={'left','center','right'}
local inner={TOP='BOTTOM',BOTTOM='TOP',LEFT='RIGHT',RIGHT='LEFT'}
local point={TOP='TOPLEFT',BOTTOM='BOTTOMLEFT',LEFT='TOPLEFT',RIGHT='TOPRIGHT'}
local function texture(frame,layer)
 local t=frame:CreateTexture(nil,layer or'ARTWORK')
 t:SetTexture(white)
 return t
end
function B.PaintWidgetIcon(host,path,style,inset)
 local icon=host.icon
 local lettering=host.iconLettering
 if lettering then lettering:Hide()end
 icon:SetVertexColor(1,1,1)
 if style=='portrait'and SetPortraitTexture and (not UnitIsVisible or UnitIsVisible('player'))then
  icon:SetTexture(nil)
  icon:SetTexCoord(0,1,0,1)
  SetPortraitTexture(icon,'player')
  if icon:GetTexture()then return end
 end
 if style~='lettering'and style~='portrait'then
  icon:SetTexCoord(inset,1-inset,inset,1-inset)
  icon:SetTexture(path)
  if style~='sparkle'or icon:GetTexture()then return end
 end
 if not lettering then
  lettering=host:CreateFontString(nil,'OVERLAY','GameFontNormal')
  host.iconLettering=lettering
  lettering:SetPoint('CENTER',icon,'CENTER')
  lettering:SetText('XP')
  lettering:SetTextColor(.93,.82,1)
  lettering:SetWordWrap(false)
 end
 icon:SetTexture(white)
 icon:SetTexCoord(0,1,0,1)
 icon:SetVertexColor(.15,.09,.23)
 local size=icon:GetWidth()
 local font=math.max(9,math.floor(size*.6+.5))
 C.Font(lettering,font,'OUTLINE')
 local width=lettering:GetStringWidth()
 if width>size-1 then C.Font(lettering,math.floor(font*(size-1)/width),'OUTLINE')end
 lettering:Show()
end
local function button(parent)
 local f=CreateFrame('Button',nil,parent)
 f:RegisterForClicks('LeftButtonUp','RightButtonUp')
 f:RegisterForDrag('LeftButton')
 f:SetScript('OnEnter',function(self)B.Enter(self)end)
 f:SetScript('OnLeave',function(self)B.Leave(self)end)
 f:SetScript('OnClick',function(self,key)B.Activate(self,key)end)
 f:SetScript('OnDragStart',function(self)B.BeginDrag(self)end)
 f:SetScript('OnDragStop',function()B.EndDrag()end)
 return f
end
local function panel()
 local p=button(UIParent)
 p:SetFrameStrata('MEDIUM')
 p.bg=texture(p,'BACKGROUND');p.bg:SetAllPoints()
 p.line=texture(p,'BORDER');p.line:SetVertexColor(.81,.64,.35,.65)
 p.art={texture(p),texture(p)}
 p.relief={};p.sheen=texture(p,'BORDER')
 p.pool={};p.used=0
 return p
end
local function anchor(frame,parent,x,y,width,height)
 frame:ClearAllPoints();frame:SetPoint('TOPLEFT',parent,'TOPLEFT',x,-y)
 frame:SetSize(width,height)
end
-- Crops of the native artwork, excluding transparent margins. Corners face
-- inward on both axes. Creatures keep their feet down on every edge.
local ornaments={
 wood={[[Interface\AchievementFrame\UI-Achievement-WoodBorder-Corner]],0,40/64,0,38/64,40/38},
 silver={[[Interface\LFGFrame\UI-LFG-FILIGREE]],12/512,58/512,78/128,108/128,46/30},
 dwarf={[[Interface\MainMenuBar\UI-MainMenuBar-EndCap-Dwarf]],0,1,52/128,1,128/76,true},
 lion={[[Interface\MainMenuBar\UI-MainMenuBar-EndCap-Human]],0,1,42/128,1,128/86,true},
}
local function ends(p,bar,vertical,span,h,depth)
 local art=ornaments[bar.art]
 local corner=art and not art[7]
 local inset=corner and 0 or 1
 local size=h-inset*2
 local length=size
 if art then
  local ratio=art[6]
  -- Fit wide silhouettes into a smaller footprint with uniform scaling.
  if art[7] and not vertical then size=math.min(size,h*1.32/ratio)end
  length=size*(vertical and 1/ratio or ratio)
 end
 local used=0
 for i,t in ipairs(p.art)do
  local joined=vertical and depth[i==1 and 'TOP' or 'BOTTOM']>0
  if joined or not bar.art or bar.art=='none' or span<length*3 or bar.intensity==0 then t:Hide()
  else
   local x=i==1 and inset or span-length-inset
   local cross=corner and 0 or (h-size)/2
   anchor(t,p,vertical and cross or x,vertical and x or cross,vertical and size or length,vertical and length or size)
   local right=bar.edge=='RIGHT' or (not vertical and i==2)
   local bottom=bar.edge=='BOTTOM' or (vertical and i==2)
   local u,v,a,b=0,1,0,1
   if art then u,v,a,b=art[2],art[3],art[4],art[5]end
   if right then u,v=v,u end
   if corner and bottom then a,b=b,a end
   t:SetTexture(art and art[1] or media..bar.art)
   t:SetTexCoord(u,v,a,b)
   t:SetAlpha(bar.intensity or 1);t:Show()
   used=length+inset
  end
 end
 return used+(bar.size=='compact' and 2 or 4)
end
-- Sample a strip of each native material at a fixed aspect ratio. The source
-- width and height may differ, so one screen unit maps to two source pixels.
local materials={
 rock={[[Interface\ItemTextFrame\ItemText-Stone-TopLeft]],256,256,.61,.65,.7},
 parchment={[[Interface\AchievementFrame\UI-Achievement-Parchment-Horizontal]],512,256,.39,.41,.45},
 marble={[[Interface\ItemTextFrame\ItemText-Marble-TopLeft]],256,256,.18,.22,.28},
}
local function stripCoords(t,vertical,u,v,a,b)
 if vertical then t:SetTexCoord(u,a,v,a,u,b,v,b)else t:SetTexCoord(u,v,a,b)end
end
local function skin(p,bar,vertical,span,h,depth)
 local bg=p.bg
 local theme=bar.theme
 local edge=bar.edge
 local outsideAtStart=edge=='TOP'or edge=='LEFT'
 -- Gradients start at the bottom or left, while texture anchors start at the top or left.
 local outsideAtMax=edge=='TOP'or edge=='RIGHT'
 local axis=vertical and 'HORIZONTAL'or 'VERTICAL'
 local alpha=theme=='clear'and 0 or (bar.opacity or .95)*(theme=='glass'and .68 or 1)
 bg:SetTexture(theme=='native'and [[Interface\DialogFrame\UI-DialogBox-Background]]or
  theme=='tooltip'and [[Interface\Tooltips\UI-Tooltip-Background]]or white)
 bg:SetAlpha(1)
 if theme=='tooltip'then
  bg:SetVertexColor(.15,.18,.23,alpha)
 elseif theme=='native'then
  bg:SetVertexColor(1,1,1,alpha)
 else
  bg:SetVertexColor(.03,.04,.055,alpha)
  bg:SetGradientAlpha(axis,
   .03,.04,.055,alpha*(outsideAtMax and .16 or .88),.03,.04,.055,alpha*(outsideAtMax and .88 or .16))
 end
 local sheen=p.sheen
 if theme=='glass'then
  local band=math.floor(h*.48)
  local offset=outsideAtStart and h-band or 0
  anchor(sheen,p,vertical and offset or 0,vertical and 0 or offset,vertical and band or span,vertical and span or band)
  sheen:SetGradientAlpha(axis,
   .67,.83,.96,alpha*(outsideAtMax and .27 or .05),.67,.83,.96,alpha*(outsideAtMax and .05 or .27))
  sheen:Show()
 else sheen:Hide()end
 -- Crop the last repeat instead of stretching the relief on short rails.
 local atlas=theme=='atlas'
 local material=materials[theme]
 local step=material and (material[2]-32)/2 or 4*h
 local repeats=atlas and 2*math.max(1,math.floor(span/(16*h)+.5)) or (material or theme=='laurel')and math.ceil(span/step)or 0
 if atlas then step=span/repeats end
 for i=1,math.max(repeats,#p.relief)do
  local t=p.relief[i]
  if i>repeats then t:Hide()
  else
   if not t then
    t=texture(p,'BORDER');p.relief[i]=t
   end
   local x=(i-1)*step
   local w=math.min(step,span-x)
   anchor(t,p,vertical and 0 or x,vertical and x or 0,vertical and h or w,vertical and w or h)
   t:SetVertexColor(1,1,1,atlas and alpha or alpha*(bar.intensity or 1)*.65)
   if material then
    local u=i%2==1 and 16/material[2] or 1-16/material[2]
    local v=u+(i%2==1 and 2 or -2)*w/material[2]
    local a,b=.5-h/material[3],.5+h/material[3]
    t:SetTexture(material[1])
    t:SetVertexColor(material[4],material[5],material[6],alpha)
    stripCoords(t,vertical,u,v,a,b)
   elseif atlas then
    -- Only expose the map's corner at free ends. Mirror adjacent repeats
    -- so the engraved band joins at the same source pixel.
    local first=i==1 and (not vertical or depth.TOP==0)
    local last=i==repeats and (not vertical or depth.BOTTOM==0)
    local u,v=(first or last)and 3/256 or 26/256,230/256
    local a,b=228/256,255/256
    if i%2==0 then u,v=v,u end
    if outsideAtStart then a,b=b,a end
    t:SetTexture([[Interface\WorldMap\UI-WorldMap-Bottom1]])
    stripCoords(t,vertical,u,v,a,b)
   else
    -- The laurel bevel is lit from the top of the source strip.
    local a,b=0,1
    if outsideAtStart then a,b=b,a end
    t:SetTexture(media..'laurel')
    stripCoords(t,vertical,0,w/(4*h),a,b)
   end
   t:Show()
  end
 end
 local line=p.line;line:ClearAllPoints()
 if bar.size=='compact'or alpha==0 then line:Hide()
 else line:SetVertexColor(.81,.64,.35,alpha*.3);line:Show()end
 line:SetPoint(inner[bar.edge],p,inner[bar.edge])
 line:SetSize(vertical and 1 or span,vertical and span or 1)
 return ends(p,bar,vertical,span,h,depth)
end
local function tile(p,n)
 local t=p.pool[n]
 if t then return t end
 t=button(p);p.pool[n]=t;t.panel=p
 t.icon=texture(t)
 t.badge=texture(t,'OVERLAY');t.badge:SetPoint('BOTTOMRIGHT',t.icon,'BOTTOMRIGHT',2,-2)
 t.name=t:CreateFontString(nil,'OVERLAY','GameFontNormal')
 for _,f in ipairs({t.name})do f:SetWordWrap(false);f:SetJustifyH('LEFT');f:SetJustifyV('MIDDLE')end
 t.name:SetTextColor(.96,.93,.84)
 t.rule=texture(t);t.rule:SetVertexColor(.85,.68,.4,.55)
 local hi=t:CreateTexture(nil,'HIGHLIGHT');hi:SetAllPoints();hi:SetTexture(white);hi:SetVertexColor(.85,.7,.37,.19)
 return t
end
local measure=UIParent:CreateFontString(nil,'OVERLAY','GameFontNormal')
measure:Hide()
local function width(s,font)
 if not s or s==''then return 0 end
 C.Font(measure,font);measure:SetText(s)
 return math.ceil(measure:GetStringWidth())
end
local function read(e,bar,refresh)
 local w=e.w
 local icon,value,_,desc,count,style=B.Read(w,bar,refresh.data)
 e.count,e.iconStyle=count,style
 if w.track then e.fraction,e.rested,e.tint=B.ReadProgress(w,refresh.data)end
 local label=w.label and w.label~=''and w.label or B.widgets[w.id].name
 local mode=e.mode
 local s=mode=='label'and label or(mode=='text'or mode=='iconText')and
  (desc or label)or value or (mode=='value'and label)
 return icon or B.widgets[w.id].icon or [[Interface\Icons\INV_Misc_QuestionMark]],
  mode~='icon'and s or''
end
local function entry(w,bar,index)
 local e={index=index,w=w}
 if w.id=='space'or w.id=='divider'then
  e.divider=w.id=='divider';e.naturalWidth=e.divider and 5 or math.max(1,math.min(128,w.width or 8))
  return e
 end
 if not B.widgets[w.id]then return end
 e.mode=B.Vertical(bar)and'icon'or w.display or B.widgets[w.id].defaultDisplay or bar.display or'iconValue'
 local compact=bar.size=='compact'
 e.font=compact and 11 or 12
 e.iconSize=compact and 14 or bar.size=='full' and 24 or 18
 e.pad=compact and 1 or 2
 e.gap=compact and 3 or 4
 e.hasIcon=e.mode:sub(1,4)=='icon'
 if e.hasIcon and e.mode~='icon'then e.small=e.iconSize+2*e.pad end
 return e
end
local function updateEntry(e,bar,refresh,fresh,new)
 if new and not refresh.active[e.w.id]then B.PrimeSample(e.w.id)end
 local previous=e.naturalWidth
 local path,text=read(e,bar,refresh)
 if text~=e.text or not previous then e.tw=width(text,e.font)end
 e.path,e.text=path,text
 e.naturalWidth=2*e.pad+e.tw+(e.hasIcon and (e.iconSize+(e.tw>0 and e.gap or 0))or 0)
 fresh[e]=true
 return previous~=e.naturalWidth
end
local function badge(t,e)
 if e.hasIcon and e.count then
  if not t.count then
   t.count=t:CreateFontString(nil,'OVERLAY','GameFontNormal')
   t.count:SetPoint('TOPRIGHT',t.icon,'TOPRIGHT',2,2)
   t.count:SetTextColor(1,.87,.32)
  end
  C.Font(t.count,e.iconSize<16 and 9 or 10,'THICKOUTLINE')
  t.count:SetText(e.count);t.count:Show()
 elseif t.count then t.count:Hide()end
 if e.hasIcon and e.w.id=='gear'and B.queuedIcon then
  local size=math.max(10,math.floor(e.iconSize*.5))
  t.badge:SetSize(size,size);t.badge:SetTexture(B.queuedIcon);t.badge:Show()
 else t.badge:Hide()end
end
-- A panel and each tile can lazily own one track. Text and icons stay above
-- the fill. The line follows the edge facing the play area on all four sides.
local colors={
 xp={.71,.46,1},rested={.27,.76,1},reputation={.34,.87,.59},hostile={.95,.51,.32},
 bags={.32,.76,.89},durability={.49,.87,.63},warning={1,.43,.23},quests={1,.79,.34},
}
local function clearTrack(host)
 local track=host.progress
 if track then
  track.owner=nil
  track.rail:Hide();track.value:Hide();track.rest:Hide();track.tip:Hide()
 end
end
local function paintTrack(host,p,e)
 local style=e.w.track
 local amount=e.fraction
 if not style or not amount then clearTrack(host);return end
 local track=host.progress
 if not track then
  track={rail=texture(host,'BORDER'),value=texture(host,'BORDER'),
   rest=texture(host,'BORDER'),tip=texture(host,'BORDER')}
  host.progress=track
 end
 local w,h=host:GetWidth(),host:GetHeight()
 local edge=p.bar.edge
 if track.owner==e and track.amount==amount and track.rested==e.rested
  and track.tint==e.tint and track.w==w and track.h==h and track.edge==edge and track.style==style then return end
 track.owner,track.style,track.w,track.h,track.edge=e,style,w,h,edge
 track.amount,track.rested,track.tint=amount,e.rested,e.tint
 local side=p.vertical
 local fill=style=='fill'or style=='barFill'
 local length=side and h or w
 local depth=side and w or h
 local thick=fill and depth or math.min(2,depth)
 local flip=edge=='LEFT'or edge=='TOP'
 local cross=flip and depth-thick or 0
 local function band(region,a,b)
  if b<=a then region:Hide();return false end
  if side then anchor(region,host,cross,length-b,thick,b-a)
  else anchor(region,host,a,cross,b-a,thick)end
  region:Show();return true
 end
 local function color(region,c,alpha)
  local r,g,b=unpack(c)
  local low=alpha*(fill and .28 or .67)
  local reverse=edge=='TOP'or edge=='RIGHT'
  region:SetGradientAlpha(side and 'HORIZONTAL'or'VERTICAL',
   r,g,b,reverse and alpha or low,r,g,b,reverse and low or alpha)
 end
 local endAt=math.min(length,math.floor(amount*length+.5))
 local restAt=math.max(endAt,math.min(length,math.floor((e.rested or 0)*length+.5)))
 band(track.rail,0,length);track.rail:SetVertexColor(.015,.019,.032,fill and .16 or .77)
 if band(track.value,0,endAt)then color(track.value,colors[e.tint],fill and .36 or .96)end
 if band(track.rest,endAt,restAt)then color(track.rest,colors.rested,fill and .20 or .64)end
 if band(track.tip,math.max(0,endAt-1),endAt)then
  track.tip:SetVertexColor(1,.95,.79,fill and .44 or 1)
 end
end
local function paintProgress(t,p,e)
 if B.BarTrack(e.w.track)then paintTrack(p,p,e)
 elseif e.w.track then paintTrack(t,p,e)end
end
local function draw(p,e,ri,h,offset)
 p.used=p.used+1
 local t=tile(p,p.used)
 t.bar=p.bar;t.e=e;t.ri=ri
 local v=p.vertical
 local pos=e.pos+p.pad
 anchor(t,p,v and offset or pos,v and pos or offset,v and h or e.width,v and e.width or h)
 t:EnableMouse(p.visible);t:Show();t.icon:Hide();t.badge:Hide();t.name:Hide();t.rule:Hide()
 if t.iconLettering then t.iconLettering:Hide()end
 if t.count then t.count:Hide()end
 clearTrack(t)
 if e.more then
  C.Font(t.name,13);t.name:SetText('+');t.name:SetJustifyH('CENTER');anchor(t.name,t,0,0,t:GetWidth(),t:GetHeight());t.name:Show()
 elseif not e.mode then
  if e.divider or B.Editing()then
   local a=e.divider and 1 or e.width
   anchor(t.rule,t,(t:GetWidth()-(v and h*.6 or a))/2,(t:GetHeight()-(v and a or h*.6))/2,v and h*.6 or a,v and a or h*.6)
   t.rule:SetAlpha(e.divider and 1 or .32);t.rule:Show()
  end
 else
  paintProgress(t,p,e)
  local x=e.pad
  if e.hasIcon then
   anchor(t.icon,t,v and (h-e.iconSize)/2 or x,(t:GetHeight()-e.iconSize)/2,e.iconSize,e.iconSize)
   B.PaintWidgetIcon(t,e.path,e.iconStyle,.07)
   t.icon:Show();x=x+e.iconSize+e.gap
   badge(t,e)
  end
  if not e.collapsed and e.tw>0 then
   C.Font(t.name,e.font);t.name:SetText(e.text);t.name:SetJustifyH('LEFT')
   -- Use the trailing inset for glyph overhang without widening the widget.
   anchor(t.name,t,x,0,e.tw+e.pad,h);t.name:Show()
  end
 end
end
local function showDurability(refresh)
 if B.Editing() or B.customizing then return true end
 local lowest=B.ReadData('durability',refresh.data)
 return lowest~=nil and lowest<.20
end
function B.Draw(p,refresh,fresh)
 if E.CountSample then E.CountSample('barDraw') end
 local bar=p.bar
 local h=B.sizes[bar.size]
 fresh=fresh or {}
 if not p.entries then
  p.entries={};p.placed={};p.showDurability=nil
  for i,w in ipairs(bar.rows[1]or{})do
   if not w.hidden then
    local e=entry(w,bar,i)
    if e then
     e.conditional=w.id=='durability'and w.lowOnly~=false
     if e.conditional and p.showDurability==nil then p.showDurability=showDurability(refresh)end
     p.entries[#p.entries+1]=e
    end
   end
  end
 end
 local groups,placed,reflow
 repeat
  groups={left={},center={},right={}};placed={};reflow=false
  for _,e in ipairs(p.entries)do
   if not e.conditional or p.showDurability then
    if not e.naturalWidth then updateEntry(e,bar,refresh,fresh,true)end
    -- Placement may collapse or move entries into overflow. Keep their measured width.
    e.width=e.naturalWidth;e.collapsed=nil
    local list=groups[e.w.anchor]or groups.left
    list[#list+1]=e
   end
  end
  B.Place(groups,p.span-2*p.pad,bar.gap or 4)
  for _,key in ipairs(anchors)do
   for _,e in ipairs(groups[key])do
    if e.mode then
     placed[e]=true
     if not p.placed[e] and not fresh[e] and updateEntry(e,bar,refresh,fresh,true)then reflow=true end
    end
   end
  end
 until not reflow
 p.placed=placed
 local ids={}
 if p.showDurability~=nil then ids.durability=true end
 p.used=0;p.count=1
 clearTrack(p)
 for _,key in ipairs(anchors)do
  for _,e in ipairs(groups[key])do
   if e.mode then ids[e.w.id]=true end
   if e.hasIcon and e.iconStyle=='portrait'then ids.portrait=true end
   if e.more then
    for _,hidden in ipairs(e.more)do
     if hidden.iconStyle=='portrait'then ids.portrait=true;break end
    end
   end
   draw(p,e,1,h,0)
  end
 end
 for i=p.used+1,#p.pool do p.pool[i]:Hide()end
 local previous=p.ids or {}
 p.ids=ids
 for id in pairs(previous)do if not ids[id]then return true end end
 for id in pairs(ids)do if not previous[id]then return true end end
 return false
end
function B.UpdateValues(p,changes,refresh)
 local redraw=false
 local fresh=p.fresh
 if fresh then wipe(fresh)else fresh={};p.fresh=fresh end
 if p.showDurability~=nil and (not changes or changes.durability)then
  local show=showDurability(refresh)
  redraw=p.showDurability~=show
  p.showDurability=show
 end
 for i=1,p.used do
  local t=p.pool[i];local e=t.e
  local iconChanged
  if e.mode and (not e.conditional or p.showDurability) and (not changes or changes[e.w.id])then
   local path,text,style=e.path,e.text,e.iconStyle
   if updateEntry(e,p.bar,refresh,fresh)then redraw=true end
   if not redraw then
    paintProgress(t,p,e)
    if e.w.id=='gear'or e.w.id=='mail'then badge(t,e)end
    iconChanged=path~=e.path or style~=e.iconStyle
    if not e.collapsed and text~=e.text then t.name:SetText(e.text)end
   end
  end
  if not redraw and e.hasIcon and (iconChanged or refresh.portrait and e.iconStyle=='portrait')then
   B.PaintWidgetIcon(t,e.path,e.iconStyle,.07)
  end
 end
 if redraw then return true,B.Draw(p,refresh,fresh)end
end
local function addHandle(edge,dist,start,span)
 local f=handles[edge]
 if not f then
  f=CreateFrame('Button',nil,UIParent,'UIPanelButtonTemplate');handles[edge]=f
  f:SetFrameStrata('DIALOG');f:SetText('+')
  f:SetScript('OnClick',function()
   if not B.Editing()or InCombatLockdown()then return end
   local d=B.DB();if not B.CanPlace(nil,edge,'compact')then return end
   local bar=B.CopyStyle(B.NewBar(edge,'compact'),d.bars[1] or d.lastStyle)
   bar.rows={{},{}}
   d.bars[#d.bars+1]=bar;B.Refresh();B.OpenSettings(bar)
  end)
 end
 local side=edge=='LEFT'or edge=='RIGHT'
 local pos=start+span*.18
 f:ClearAllPoints();f:SetSize(24,22);f:SetPoint(point[edge],UIParent,point[edge],side and (edge=='LEFT'and dist or -dist)or pos,side and -pos or edge=='TOP'and -dist or dist);f:Show()
end
function B.RefreshOpacity()
 for _,p in ipairs(panels)do
  if p.bar then skin(p,p.bar,p.vertical,p.span,B.sizes[p.bar.size],p.depth)end
 end
end
function B.BuildPanels(stacks)
 for _,f in pairs(handles)do f:Hide()end
 local count=0
 local depth={TOP=0,BOTTOM=0}
 for _,edge in ipairs(B.edges)do
  local side=edge=='LEFT'or edge=='RIGHT'
  local start=side and depth.TOP or 0
  local span=side and UIParent:GetHeight()-start-depth.BOTTOM or UIParent:GetWidth()
  local dist=0
  for _,bar in ipairs(stacks[edge]or{})do
   count=count+1
   local p=panels[count]or panel();panels[count]=p
   local h=B.sizes[bar.size]
   p:SetFrameStrata(B.Editing()and'DIALOG'or'MEDIUM')
   p:SetFrameLevel(B.Editing()and 90 or 8)
   p:ClearAllPoints();p:SetSize(side and h or span,side and span or h)
   p:SetPoint(point[edge],UIParent,point[edge],side and (edge=='LEFT'and dist or -dist)or 0,side and -start or edge=='TOP'and -dist or dist)
   p.bar=bar;p.vertical=side;p.span=span;p.dist=dist;p.start=start
   p.depth=depth
   p.pad=skin(p,bar,side,span,h,depth)
   p.entries=nil
   dist=dist+h
  end
  depth[edge]=dist
  if stacks[edge]and B.Editing()and B.CanPlace(nil,edge,'compact')then addHandle(edge,dist,start,span)end
 end
 for i=count+1,#panels do panels[i]:Hide();panels[i].bar=nil end
end

end)()

;(function()
local E=EpochModsStormscion
local B=E.StormBar
local function cursor()
 local x,y=GetCursorPosition()
 local s=UIParent:GetEffectiveScale()
 return x/s,y/s
end
local function localXY(p)
 local x,y=cursor()
 local dx,dy=x-p:GetLeft(),p:GetTop()-y
 if p.vertical then return dy,dx end
 return dx,dy
end
local function destination(p)
 local along=localXY(p)
 local ri=1
 local anchor=along<p.span/3 and'left'or along>p.span*2/3 and'right'or'center'
 local index=#p.bar.rows[ri]+1
 local min=math.huge
 local line=along
 for i=1,p.used do
  local t=p.pool[i];local e=t.e
  if ri==t.ri and e.w then
   local delta=along-(p.pad+e.pos+e.width/2)
   local distance=math.abs(delta)-e.width/2
   if distance<min and distance<28 then
    min=distance;anchor=e.w.anchor;index=e.index+(delta>0 and 1 or 0)
    line=p.pad+e.pos+(delta>0 and e.width or 0)
   end
  end
 end
 return ri,anchor,index,line
end
local hover,at,closeAt,pinned,tray,drag,ghost,detail,detailAction
local function close()
 if detail then detail:Hide();detailAction:Hide()end
 if hover and GameTooltip:IsOwned(hover)then GameTooltip:Hide()end
 if tray then tray:Hide()end
 hover,at,closeAt,pinned=nil,nil,nil,nil
end
B.ClosePopups=close
local function attach(frame,owner)
 local edge=owner.bar.edge
 local p1,p2='TOP','BOTTOM'
 if edge=='BOTTOM'then p1,p2='BOTTOM','TOP'
 elseif edge=='LEFT'then p1,p2='LEFT','RIGHT'
 elseif edge=='RIGHT'then p1,p2='RIGHT','LEFT'end
 frame:ClearAllPoints();frame:SetPoint(p1,owner,p2)
end
local function invoke(w,t)
 if B.Click(w,t)==false then return false end
 return true
end
local function pinDetails(t)
 if not detail then
  detail=CreateFrame('GameTooltip','StormBarDetails',UIParent,'GameTooltipTemplate')
  detail:SetClampedToScreen(true)
  detailAction=CreateFrame('Button',nil,detail,'UIPanelButtonTemplate')
  detailAction:SetSize(125,21)
  detailAction:SetScript('OnClick',function(self)
   local action=self.action;close()
   if not InCombatLockdown()then action.click()end
  end)
  if UISpecialFrames then table.insert(UISpecialFrames,'StormBarDetails')end
 end
 local w=t.e.w
 detail:SetOwner(t,'ANCHOR_NONE');detail:ClearLines()
 B.Tooltip(w,detail)
 local action=B.widgets[w.id].pinAction
 if action then
  detail:AddLine(' ');detail:AddLine(' ')
  detailAction.action=action;detailAction:SetText(action.label)
  detailAction:SetPoint('BOTTOM',detail,'BOTTOM',0,6);detailAction:Show()
 end
 attach(detail,t);detail:Show()
end
local function showTray(t,list)
 if not tray then
  tray=CreateFrame('Frame',nil,UIParent)
  tray:SetFrameStrata('FULLSCREEN_DIALOG');tray:SetClampedToScreen(true);tray:EnableMouse(true)
  tray:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1})
  tray:SetBackdropColor(.03,.04,.06,.97);tray:SetBackdropBorderColor(.42,.35,.22,.95)
  tray.buttons={}
  tray:EnableMouseWheel(true)
  tray:SetScript('OnMouseWheel',function(self,d)
   self.offset=math.max(0,math.min(#self.list-12,self.offset-d*3));self.render()
  end)
  tray.render=function()
   for i,b in ipairs(tray.buttons)do
    local item=tray.list[i+tray.offset]
    if item then
     b.item=item;b.label:SetText(item.label or'')
     B.PaintWidgetIcon(b,item.icon,item.iconStyle,0);b:Show()
    else b:Hide()end
   end
  end
  for i=1,12 do
   local b=CreateFrame('Button',nil,tray);tray.buttons[i]=b
   b:SetPoint('TOPLEFT',6,-5-(i-1)*24);b:SetSize(202,24)
   b:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
   b.icon=b:CreateTexture(nil,'ARTWORK');b.icon:SetSize(18,18);b.icon:SetPoint('LEFT',3,0)
   b.label=b:CreateFontString(nil,'OVERLAY','GameFontNormal');b.label:SetPoint('LEFT',27,0)
   b.label:SetWidth(172);b.label:SetJustifyH('LEFT');b.label:SetWordWrap(false)
   b:RegisterForClicks('LeftButtonUp','RightButtonUp')
   b:SetScript('OnClick',function(self,key)
    local item,owner=self.item,hover
    close()
    if InCombatLockdown()then return end
    if not owner or not item then return end
    if key=='RightButton'then B.Context(owner,owner.bar,owner.ri,item.w or owner.e.w)
    elseif B.Editing()then B.OpenSettings(owner.bar,owner.ri,item.w or owner.e.w)
    elseif item.click then item.click(self)end
   end)
  end
 end
 tray.list=list;tray.offset=0;tray.render()
 tray:SetSize(214,10+math.min(12,#list)*24);attach(tray,t);tray:Show()
end
function B.RefreshTrayPortrait()
 if not tray or not tray:IsShown()then return end
 for _,b in ipairs(tray.buttons)do
  if b:IsShown()and b.item.iconStyle=='portrait'then B.PaintWidgetIcon(b,b.item.icon,'portrait',0)end
 end
end
local function show(t,tipOnly)
 local e=t.e
 if not e or not e.mode and not e.more then return end
 if e.more then
  local list={}
  for _,x in ipairs(e.more)do
   local w=x.w
   local icon,value,_,_,_,style=B.Read(w,t.bar)
   list[#list+1]={label=B.widgets[w.id].name..'  '..(value or''),icon=icon,iconStyle=style,w=w,click=function()invoke(w,t)end}
  end
  showTray(t,list);return
 end
 local items=not tipOnly and not B.Editing()and not InCombatLockdown()and B.Tray and B.Tray(e.w,t.bar)
 if items and #items>0 then showTray(t,items);return end
 GameTooltip:SetOwner(t,'ANCHOR_NONE')
 GameTooltip:ClearLines()
 B.Tooltip(e.w,GameTooltip)
 if B.Editing()or B.customizing then GameTooltip:AddLine('Drag to move. Shift-drag to move the bar.',1,.8,.3)end
 attach(GameTooltip,t);GameTooltip:Show()
end
function B.Enter(t)
 if pinned or drag or not t.e then return end
 close();hover=t;at=GetTime()+.18
end
function B.Leave(t)
 if t==hover and not pinned then at=nil;closeAt=GetTime()+.3 end
end
function B.Activate(t,key)
 if drag or not t.bar then return end
 if InCombatLockdown()then
  if key=='LeftButton'and t.e and t.e.mode then B.Click(t.e.w,t)end
  return
 end
 local same=pinned and hover==t
 close()
 if same and key=='LeftButton'then return end
 local e=t.e
 local ri,_,idx=destination(t.panel or t)
 if key=='RightButton'then B.Context(t,t.bar,t.ri or ri,e and e.w,idx)
 elseif e and e.more then hover=t;pinned=true;show(t)
 elseif B.Editing()or not e or not e.mode then B.OpenSettings(t.bar,t.ri or ri,e and e.w)
 elseif not invoke(e.w,t)then hover=t;pinned=true;pinDetails(t)end
end
function B.HoldEdge(edge)
 return hover and hover.bar and hover.bar.edge==edge or B.ContextOnEdge and B.ContextOnEdge(edge)
end
local function target()
 for _,p in ipairs(B.panels)do
  if p.bar and p:IsShown()and p:IsMouseOver()then return p end
 end
end
local function edgeAt()
 local x,y=cursor()
 local distances={TOP=UIParent:GetHeight()-y,BOTTOM=y,LEFT=x,RIGHT=UIParent:GetWidth()-x}
 local edge,min=nil,100
 for k,v in pairs(distances)do if v<min then edge,min=k,v end end
 return edge
end
local function barTarget(panel)
 local edge=panel and panel.bar.edge or edgeAt()
 if not edge then return end
 for _,bar in ipairs(B.DB().bars)do
  if bar.edge==edge then return edge,bar end
 end
 return edge
end
function B.BeginDrag(t)
 if not (B.Editing()or B.customizing)or InCombatLockdown()then return end
 if t.panel and IsShiftKeyDown and IsShiftKeyDown()then t=t.panel end
 if t.e and t.e.more then return end
 close()
 drag=t
 if not ghost then
  ghost=CreateFrame('Frame',nil,UIParent);ghost:SetFrameStrata('TOOLTIP');ghost:SetSize(240,28);ghost:SetClampedToScreen(true)
  local bg=ghost:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetTexture(0,0,0,.93)
  ghost.label=ghost:CreateFontString(nil,'OVERLAY','GameFontNormal');ghost.label:SetPoint('CENTER')
  ghost.mark=CreateFrame('Frame',nil,UIParent);ghost.mark:SetFrameStrata('TOOLTIP')
  ghost.line=ghost.mark:CreateTexture(nil,'OVERLAY')
  ghost.line:SetAllPoints();ghost.line:SetTexture(1,.75,.24,1)
  ghost:EnableKeyboard(true);ghost:SetScript('OnKeyDown',function(_,key)if key=='ESCAPE'then B.EndDrag(true)end end)
 end
 ghost:Show()
end
local function swap(a,b)
 if InCombatLockdown()then return end
 local list=B.DB().bars
 local ai,bi
 for i,v in ipairs(list)do if v==a then ai=i elseif v==b then bi=i end end
 if ai and bi and B.CanPlace(a,b.edge,a.size,b)and B.CanPlace(b,a.edge,b.size,a)then
  a.edge,b.edge=b.edge,a.edge;list[ai],list[bi]=b,a;B.Refresh();B.UpdateEditor()
 end
end
function B.EndDrag(cancel)
 if not drag then return end
 local t=drag;drag=nil;ghost:Hide();ghost.mark:Hide()
 if cancel or not (B.Editing()or B.customizing)or InCombatLockdown()then return end
 local p=target()
 if t.e then
  if not p then return end
  local ri,a,i=destination(p)
  B.MoveWidget(t.bar.rows[t.ri],t.e.w,p.bar.rows[ri],a,i)
 else
  local edge,other=barTarget(p)
  local source=t.bar
  if not edge or edge==source.edge then return end
  local ok=B.MoveBar(source,edge,other)
  if ok=='swap'then
   StaticPopupDialogs.STORMBAR_SWAP={text='Swap these StormBars?',button1=YES,button2=CANCEL,
    timeout=0,whileDead=true,hideOnEscape=true,OnAccept=function()
     if (B.Editing()or B.customizing)and other.edge==edge then swap(source,other)end
    end}
   StaticPopup_Show('STORMBAR_SWAP');return
  elseif not ok then E.Print('No space on that edge.');return end
 end
 B.Refresh();B.UpdateEditor()
end
function B.InteractTick(now)
 if drag then
  local x,y=cursor();local p=target()
  ghost:ClearAllPoints();ghost:SetPoint('BOTTOM',UIParent,'BOTTOMLEFT',x,y+15)
  ghost.mark:Hide()
  if drag.e and p then
   local ri,a,_,line=destination(p)
   local h=B.sizes[p.bar.size]/p.count
   local offset=(ri-1)*h
   ghost.mark:ClearAllPoints();ghost.mark:SetSize(p.vertical and h or 2,p.vertical and 2 or h)
   ghost.mark:SetPoint('TOPLEFT',p,'TOPLEFT',p.vertical and offset or line,p.vertical and -line or -offset)
   ghost.line:SetAlpha(1);ghost.mark:Show();ghost.line:Show()
   local w=drag.e.w
   ghost.label:SetText((B.widgets[w.id]and B.widgets[w.id].name or w.id)..'  /  '..p.bar.edge..'  /  '..a)
  elseif not drag.e then
   local edge,other=barTarget(p)
   if edge and edge~=drag.bar.edge then
    local side=edge=='LEFT'or edge=='RIGHT'
    local h=B.sizes[drag.bar.size]
    ghost.mark:ClearAllPoints()
    ghost.mark:SetPoint(edge,UIParent,edge)
    ghost.mark:SetSize(side and h or UIParent:GetWidth(),side and UIParent:GetHeight()or h)
    ghost.line:SetAlpha(.27);ghost.mark:Show();ghost.line:Show()
    ghost.label:SetText((other and 'Swap bars' or 'Move bar')..'  /  '..edge)
   else ghost.label:SetText('Drag to another edge')end
  else ghost.label:SetText('Drop here to cancel')end
 elseif hover then
  if not hover:IsVisible()then close()
  elseif at and now>=at then at=nil;show(hover)
  elseif tray and tray:IsShown()and tray:IsMouseOver()then closeAt=nil
  elseif pinned and detail and detail:IsShown()and detail:IsMouseOver()then return
  elseif pinned and hover.e and not hover.e.more and detail and not detail:IsShown()then close()
  elseif pinned then
   if (IsMouseButtonDown('LeftButton')or IsMouseButtonDown('RightButton'))and not hover:IsMouseOver()then close()end
  elseif not hover:IsMouseOver()then
   closeAt=closeAt or now+.3;if now>=closeAt then close()end
  end
 end
end

end)()

;(function()
local E=EpochModsStormscion
local B=E.StormBar
local driver=CreateFrame('Frame')
local active,overlays,changes={},{},{}
local editing,dirty,layout,ready,running,combat
local nextSample,nextReveal=0,0
local interests={BAG_UPDATE={'bags'},PLAYER_MONEY={'gold'},UPDATE_INVENTORY_DURABILITY={'durability'},
 PLAYER_EQUIPMENT_CHANGED={'gear','durability'},PLAYER_XP_UPDATE={'xp'},PLAYER_LEVEL_UP={'xp'},
 UPDATE_FACTION={'reputation','xp'},FRIENDLIST_UPDATE={'friends'},GUILD_ROSTER_UPDATE={'guild'},
 PLAYER_GUILD_UPDATE={'guild'},UPDATE_PENDING_MAIL={'mail'},MAIL_INBOX_UPDATE={'mail'},MAIL_SHOW={'mail'},MAIL_CLOSED={'mail'},
 QUEST_LOG_UPDATE={'quests'},UPDATE_EXHAUSTION={'xp'},PLAYER_UPDATE_RESTING={'xp'},
 ZONE_CHANGED={'zone','coords'},ZONE_CHANGED_NEW_AREA={'zone','coords'},ZONE_CHANGED_INDOORS={'zone','coords'},
 UNIT_PORTRAIT_UPDATE={'portrait'},UNIT_MODEL_CHANGED={'portrait'},UPDATE_SHAPESHIFT_FORM={'portrait'}}
local portraitUnitEvents={UNIT_PORTRAIT_UPDATE=true,UNIT_MODEL_CHANGED=true}
local function interested(ids,set)
 for _,id in ipairs(ids)do if set[id]then return true end end
end
function B.PositionToolbar()
 local toolbar=E.Setup and E.Setup.previewBack
 if not toolbar or not toolbar.GetPoint then return end
 local anchor,parent,relative,x,y=toolbar:GetPoint()
 if anchor~='TOP'or parent~=UIParent or relative~='TOP'or x~=0 or math.abs(y+(toolbar.stormInset or 16))>.01 then return end
 local top=0
 if editing then
  for _,p in ipairs(B.panels)do
   if p.bar and p.bar.edge=='TOP'then top=top+B.sizes[p.bar.size]end
  end
 end
 toolbar.stormInset=math.max(16,top+6)
 toolbar:SetPoint('TOP',UIParent,'TOP',0,-toolbar.stormInset)
end
local function nowCombat()return InCombatLockdown()or UnitAffectingCombat('player')end
function B.Editing()return editing end
function B.Dirty(id)
 if id then changes[id]=true
 else dirty=true end
end
local fading={}
-- Start each eased transition at the current opacity, even on a reversal.
local function paintFade(p,now)
 local v=math.max(0,math.min(1,(now-p.fadeAt)/p.fadeDuration))
 p.fadeAlpha=v==1 and p.targetAlpha or p.fromAlpha+(p.targetAlpha-p.fromAlpha)*v*v*(3-2*v)
 p:SetAlpha(p.fadeAlpha)
 if v==1 then
  fading[p]=nil
  if p.targetAlpha==0 then p:Hide()end
 end
end
local function transition(p,target,instant,combatChange)
 if not instant and p.targetAlpha==target then return false end
 local changed=instant or p.visible~=(target>0)
 local now=GetTime()
 if fading[p]then paintFade(p,now)end
 local show=target>0
 p.targetAlpha=target
 p.visible=show
 if changed then
  p:EnableMouse(show)
  for i=1,p.used do p.pool[i]:EnableMouse(show)end
 end
 if instant or editing or p.fadeAlpha==target or (E.ReducedMotion and E.ReducedMotion())then
  fading[p]=nil;p.fadeAlpha=target
  p:SetAlpha(target)
  if show then p:Show()else p:Hide()end
 else
  p.fromAlpha=p.fadeAlpha
  if combatChange then p.fadeDuration=target>p.fromAlpha and .44 or .52
  else p.fadeDuration=target>p.fromAlpha and .22 or .28 end
  p.fadeAt=now;fading[p]=true
  if show and changed then p:Show()end
 end
 return changed
end
local function visibleIDs()
 local visible={}
 for _,p in ipairs(B.panels)do
  if p.bar and p.visible then
   for id in pairs(p.ids)do visible[id]=true end
  end
 end
 for event,ids in pairs(interests)do
  local was,want=interested(ids,active),interested(ids,visible)
  if was~=want then
   if want then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
  end
 end
 if active.mail and not visible.mail then B.MailChanged()end
 active=visible
end
local function syncReplacements()
 local zone,bags,menu=false,false,false
 for _,p in ipairs(B.panels)do
  if p.bar and p.visible then
   for i=1,p.used do
    local tile=p.pool[i]
    local e=tile.e
    if e.mode and tile:IsShown()then
     local id=e.w.id
     if id=='zone'and not B.Vertical(p.bar)and e.mode~='icon'and e.mode~='label'
      and not e.collapsed and e.text and e.text~=''and e.text~=(e.w.label or B.widgets.zone.name)then zone=true end
     if not p.bar.hover and (not tile.IsMouseEnabled or tile:IsMouseEnabled())then
      if id=='bags'then bags=true end
      if id=='menu'then menu=true end
     end
    end
   end
  end
 end
 if B.insets and (B.zone~=zone or B.bags~=bags or B.menu~=menu)then
  B.zone,B.bags,B.menu=zone,bags,menu
  B.ApplyEdges(B.insets,zone,bags,menu)
 end
end
local function visibility(instant,combatChange)
 local changed=instant
 local refresh
 if instant then dirty=nil;wipe(changes)end
 for _,p in ipairs(B.panels)do
  local b=p.bar
  if b then
   local alpha=1
   if combat and b.combat~=false then alpha=b.combat=='dim' and .2 or 0 end
   if not editing and not B.customizing and b.hover and not overlays[b.edge].shown then alpha=0 end
   if transition(p,alpha,instant,combatChange)then
    changed=true
    if p.visible then
     refresh=refresh or {active=active,data={}}
     p.entries=nil
     B.Draw(p,refresh)
    end
   end
  end
 end
 if changed then
  visibleIDs()
  syncReplacements()
 end
end
function B.SetCustomizing(on)
 if B.customizing==on then return end
 B.customizing=on
 B.Dirty('durability')
 if not on then B.EndDrag(true)end
 if running and not editing and not InCombatLockdown()then visibility()end
end
local function reveal(now)
 local x,y=GetCursorPosition()
 local scale=UIParent:GetEffectiveScale()
 x,y=x/scale,y/scale
 for edge,o in pairs(overlays)do
  local side=edge=='LEFT'or edge=='RIGHT'
  local along=side and UIParent:GetHeight()-y or x
  local d=edge=='TOP'and UIParent:GetHeight()-y or edge=='LEFT'and x or edge=='BOTTOM'and y or UIParent:GetWidth()-x
  local inside=along>=o.start and along<=o.finish and d>=o.from and d<=((o.shown or fading[o.panel])and o.to or o.from+3)
  local want=not not (inside or B.HoldEdge(edge))
  if o.shown==want then o.due=nil
  elseif (want and fading[o.panel])or (o.due and o.due<=now)then
   o.shown=want;o.due=nil;visibility()
  elseif not o.due then o.due=now+(want and .10 or .30)end
 end
end
local refresh={data={}}
local function tick(self,elapsed)
 if layout and not InCombatLockdown()then B.Refresh();return end
 local now=GetTime()
 B.InteractTick(now)
 if next(fading)then for p in pairs(fading)do paintFade(p,now)end end
 if now>=nextSample and (active.coords or active.performance or active.clock or active.dungeonfinder)then
  nextSample=now+(active.coords and .25 or 1)
  B.Sample(active,now)
 end
 if dirty or next(changes)then
  local redraw,subscribed=false,false
  wipe(refresh.data)
  refresh.active,refresh.portrait=active,changes.portrait
  for _,p in ipairs(B.panels)do
   if p.bar and p.visible then
    local placed,updated=B.UpdateValues(p,not dirty and changes or nil,refresh)
    redraw=redraw or placed
    subscribed=subscribed or updated
   end
  end
  if changes.portrait then B.RefreshTrayPortrait()end
  local check=dirty or redraw or changes.zone
  dirty=nil;wipe(changes)
  if subscribed then visibleIDs()end
  if check then syncReplacements()end
 end
 if not editing and next(overlays)and now>=nextReveal then nextReveal=now+.04;reveal(now)end
end
function B.Refresh()
 if not ready then return end
 if InCombatLockdown()then layout=true;return end
 layout=nil;combat=nowCombat()
 B.EndDrag(true);B.ClosePopups()
 local d=E.Settings('stormbar')
 running=d.enabled==true
 wipe(overlays)
 local stacks,insets={},nil
 if running then
  d=B.DB()
  stacks,insets=B.Stacks(d)
  for _,bar in ipairs(d.bars)do
   bar.rows=bar.rows or{}
   bar.rows[1]=bar.rows[1]or{};bar.rows[2]=bar.rows[2]or{}
  end
 end
 B.BuildPanels(stacks)
 B.PositionToolbar()
 for _,p in ipairs(B.panels)do
  fading[p]=nil
  local b=p.bar
  if b and b.hover then
   local o=overlays[b.edge]or{panel=p,from=p.dist,start=p.start,finish=p.start+p.span,shown=false}
   o.to=p.dist+B.sizes[b.size];overlays[b.edge]=o
  end
 end
 B.insets=insets;B.zone=nil
 if not running then B.RestoreEdges();B.insets=nil end
 visibility(true)
 driver:SetScript('OnUpdate',running and tick or nil)
end
function B.SetEditing(on)
 on=not not on
 if editing==on then
  if running then B.Refresh()end
  return
 end
 editing=on
 B.CloseEditor();B.Refresh()
end
function B.ApplySettings()
 B.CloseEditor();B.Refresh()
end
function B.Unlock()
 if InCombatLockdown()then return end
 if not B.DB().enabled then E.Print('Enable StormBar before arranging it.');return end
 E.Setup.StartArrangement('stormbar')
end
function B.Customize()return B.OpenDestination('customize')end
local events={'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED',
 'DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED'}
for _,event in ipairs(events)do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_LOGIN'or event=='PLAYER_ENTERING_WORLD'then ready=true;B.Refresh()
 elseif event=='PLAYER_REGEN_ENABLED'then
  combat=false
  if layout then B.Refresh()elseif running then visibility(false,true)end
 elseif running then
  if event=='PLAYER_REGEN_DISABLED'then
   combat=true;B.EndDrag(true);B.ClosePopups();B.CloseEditor();visibility(false,true)
  elseif event=='UI_SCALE_CHANGED'or event=='DISPLAY_SIZE_CHANGED'then layout=true
  elseif interests[event]then
   if portraitUnitEvents[event]and unit and unit~='player'then return end
   for _,id in ipairs(interests[event])do
    if active[id]then
     if id=='mail'then B.MailChanged(event)end
     changes[id]=true
    end
   end
  else dirty=true end
 end
end)
local tools={{type='action',method='Customize',label='Customize StormBar',destination='customize',
 tooltip='Set edges, size, themes, widgets and visibility. You can also use /sui bar.'}}
for _,entry in ipairs(B.Replacements)do
 tools[#tools+1]={key=entry.key,type='toggle',default=entry.key=='replaceZone',label=entry.label,
  replacement=true,tooltip=entry.tooltip,aliases='native replacement controls'}
end
local destinations={}
local function destination(id,label,aliases)
 destinations[#destinations+1]={type='action',label=label,settingID='stormbar:'..id,destination=id,aliases=aliases}
end
destination('opacity','Opacity (%)','appearance background transparency')
destination('edge','Move to edge','top bottom left right position')
destination('combat','In combat','combat visibility dim hide stay visible')
for _,id in ipairs(B.order)do
 local widget=B.widgets[id]
 local aliases=id=='durability'and 'repair damaged equipment below 20%'or id=='dungeonfinder'and 'dungeon finder lfg queue role'or id
 if widget.progress then
  aliases=aliases..' progress meter line bar fill'
  if id=='xp' then aliases=aliases..' rested level' end
 end
 destination('widget:'..id,widget.name..' display',aliases)
end
E.CPA.RegisterModule('stormbar',B,{title='StormBar',description='Right-click a widget to change its display. Right-click empty space to add shortcuts. Drag in Arrange frames.',
 actions={{method='Unlock',label='Arrange frames'}},sections={
 {id='stormbar_tools',title='Bars and widgets',showWhenDisabled=true,fields=tools},
 {id='stormbar_editor',title='Customize StormBar',editorOnly=true,fields=destinations},
}})

end)()
