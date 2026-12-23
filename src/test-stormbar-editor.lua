-- Exercise the editor through controls and right-click menus with 3.3.5a button methods.
local here=(arg and arg[0] or ''):match('^(.*[/\\])') or ''
local frames={}
local methods={}
local function noop() end
for _,method in ipairs({'SetPoint','ClearAllPoints','SetFrameStrata','SetFrameLevel',
    'SetJustifyH','SetTextColor','SetTexture','EnableMouse','EnableMouseWheel','SetScrollChild',
    'ClearFocus','SetMaxLetters','SetFocus','HighlightText','SetFont','SetAllPoints','SetTexCoord',
    'SetJustifyV','SetVertexColor','SetBackdrop','SetBackdropColor','SetBackdropBorderColor','SetTextInsets',
    'SetClampedToScreen','SetAutoFocus','SetWordWrap','RegisterForClicks','SetAlpha'}) do methods[method]=noop end

function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetWidth() return self.width or 1 end
function methods:GetHeight() return self.height or 1 end
function methods:SetTexture(path) self.texture=path end
function methods:GetTexture() return self.texture end
function methods:GetParent()return self.parent end
function methods:GetPoint()end
function methods:GetFontString()return self end
function methods:SetChecked(on)self.checked=on end
function methods:GetChecked()return self.checked end
function methods:IsProtected()return false end
function methods:SetScale(scale) self.scale=scale end
function methods:GetEffectiveScale() return self.scale or (self.parent and self.parent:GetEffectiveScale()) or 1 end
function methods:SetScript(event,handler) self.scripts[event]=handler end
function methods:HookScript(event,handler)
    local old=self.scripts[event]
    self.scripts[event]=function(...) if old then old(...) end;handler(...) end
end
function methods:Fire(event,...)
    if self.scripts[event] then return self.scripts[event](self,...) end
end
function methods:RegisterEvent(event) self.event=event;self.events[event]=true end
function methods:UnregisterEvent(event)self.events[event]=nil end
function methods:Show() self.shown=true end
function methods:Hide()
    if not self.shown then return end
    self.shown=false
    self:Fire('OnHide')
end
function methods:IsShown() return self.shown end
function methods:SetText(text) self.text=text;self:Fire('OnTextChanged') end
function methods:GetText() return self.text or '' end
function methods:GetStringWidth() return #self:GetText()*6 end
function methods:GetStringHeight() return 12 end
function methods:Enable() self.enabled=true end
function methods:Disable() self.enabled=false end
function methods:Click()
    assert(self.shown and self.enabled,'attempted to click a disabled or hidden button: '..self:GetText())
    self:Fire('OnClick')
end
function methods:SetVerticalScroll(offset) self.offset=offset end
function methods:GetVerticalScroll() return self.offset or 0 end
function methods:CreateTexture() return CreateFrame('Texture',nil,self) end
function methods:CreateFontString() return CreateFrame('FontString',nil,self) end

function CreateFrame(kind,name,parent)
    local frame=setmetatable({kind=kind,parent=parent,scripts={},events={},shown=true,enabled=true},{__index=methods})
    if name then _G[name]=frame end
    frames[#frames+1]=frame
    return frame
end
UIParent=CreateFrame('Frame')
UIParent:SetSize(1024,768)
local combat,editing=false,false
function InCombatLockdown() return combat end
function GetCursorPosition() return 65,740 end
function OpenAllBags() end
function GetContainerNumSlots(id) return id==0 and 16 or 0 end
function GetContainerNumFreeSlots() return 12,0 end
function ToggleFrame() end
function GetRealZoneText() return 'Tanaris' end
function GetSubZoneText() return 'Gadgetzan' end
function ShowUIPanel() end
function HideUIPanel() end
GameMenuFrame={}
WorldMapFrame={}

local db={enabled=false,bars={},ignore={}}
local messages,refreshes,arrangements={},0,0
local popup=CreateFrame('Frame',nil,UIParent)
popup:Hide()
popup:SetScript('OnHide',function(self) self.anchor=nil end)

local E={CPA={},ResourceConfigUI={},Setup={}}
EpochModsStormscion=E
function E.Settings() return db end
function E.Print(message) messages[#messages+1]=message end
function E.GetConfigScale() return 1 end
function E.OpenConfig() end
function E.Setup.StartArrangement(feature)
    assert(feature=='stormbar')
    arrangements=arrangements+1
    editing=true
    return true
end
function E.CPA.SetArrangementPanelAppearance() end
function E.CPA.ConfigureArrangementPanel(frame,options)
    frame.close=CreateFrame('Button',nil,frame)
    frame.close:SetScript('OnClick',options.dismiss)
    frame.grip=options.grip
end
function E.CPA.ShowArrangementPanel(frame) frame:Show() end
function E.ResourceConfigUI.Divider() end
function E.ResourceConfigUI.Text(parent,value)
    local text=CreateFrame('FontString',nil,parent)
    text:SetText(value)
    return text
end
function E.ResourceConfigUI.Button(parent,label,width,callback)
    local button=CreateFrame('Button',nil,parent)
    button:SetText(label)
    button:SetWidth(width)
    button:SetScript('OnClick',callback)
    return button
end
function E.ResourceConfigUI.EditBox(parent,width,height)
    local box=CreateFrame('EditBox',nil,parent)
    box:SetSize(width,height)
    return box
end
function E.ResourceChoiceMenu(anchor,options,current,choose)
    if popup:IsShown() and popup.anchor==anchor then popup:Hide();return popup end
    popup.anchor,popup.options,popup.choose=anchor,options,choose
    popup:SetSize(325,math.min(10,#options)*22+8)
    popup:Show()
    return popup
end

dofile(here..'epoch-mods-stormbar-core.lua')
dofile(here..'epoch-mods-stormbar-widgets.lua')
local B=E.StormBar
function hooksecurefunc()end
MainMenuBarBackpackButton=CreateFrame('Button',nil,UIParent)
MainMenuMicroButton=CreateFrame('Button',nil,UIParent)
MinimapZoneText=CreateFrame('FontString',nil,UIParent)
MinimapBorderTop=CreateFrame('Texture',nil,UIParent)
E.Interface={Minimap={SetStormBarZoneReplacement=function(on)MinimapZoneText.hidden=on end}}
dofile(here..'epoch-mods-stormbar-edges.lua')
B.EdgeNames={'PlayerFrame','MinimapCluster'}
function B.HasBagBinding()return 'B' end
function B.Editing() return editing end
function B.Refresh() refreshes=refreshes+1 end
dofile(here..'epoch-mods-stormbar-editor.lua')

local function menu(label)
    assert(popup:IsShown(),'expected an open choices menu')
    for _,entry in ipairs(popup.options) do
        if entry.label:sub(1,#label)==label then return entry end
    end
    error('choice missing: '..label)
end

local function pick(label)
    local entry=menu(label)
    assert(not entry.disabled and not entry.heading,'choice disabled: '..label)
    popup:Hide()
    popup.choose(entry.value)
end

local frame=B.OpenSettings()
local function line(label)
    for _,row in ipairs(frame.lines) do
        if row:IsShown() and row.label:GetText()==label then return row end
    end
    for _,row in ipairs(frame.lines) do
        if row:IsShown() and row.label:GetText():sub(1,#label)==label then return row end
    end
    error('editor row missing: '..label)
end

local function enter(label,value)
    local row=line(label)
    row.input:SetText(value)
    row.input:Fire('OnEnterPressed')
end

assert(frame:IsShown() and frame.grip and frame.master:GetText()=='Enable StormBar')
assert(frame.master.SetEnabled==nil)
frame.master:Click()
assert(db.enabled and refreshes==1 and frame.master:GetText()=='Disable StormBar')
frame.add:Click()
local top=db.bars[1]
assert(top.edge=='TOP' and top.size=='compact' and not frame.map)
assert(not B.CanPlace(nil,'TOP','normal'))
frame.edges.BOTTOM:Click()
frame.add:Click()
local second=db.bars[2]
line('In combat').action:Click();pick('Dim to 20%');assert(second.combat=='dim')
line('In combat').action:Click();pick('Stay visible');assert(second.combat==false)
line('In combat').action:Click();pick('Hide');assert(second.combat==true)
line('Size').action:Click()
pick('Normal')
assert(second.size=='normal')
line('Size').action:Click()
pick('Full')
assert(second.size=='full' and not B.CanPlace(nil,'BOTTOM','compact'))
frame.add:Click()
assert(second.enabled==false and frame.add:GetText()=='Show bar')
frame.add:Click()
assert(second.enabled)
frame.tabs.Appearance:Click()
line('Theme').action:Click()
pick('Glass')
line('End artwork').action:Click()
pick('Gryphons')
local paints=0
function B.RefreshOpacity() paints=paints+1 end
enter('Opacity','60')
assert(paints==1)
enter('Art intensity','45')
assert(top.theme=='glass' and top.intensity==.45)
assert(second.theme=='glass' and second.art=='gryphon' and second.opacity==.6 and second.intensity==.45)

local holder=CreateFrame('Button',nil,UIParent)
local duplicate={id='gold',anchor='left',hidden=true}
local originalCount=#top.rows[1]
table.insert(top.rows[1],duplicate)
B.Context(holder,top,1,nil)
pick('Add widget')
pick('Show Gold')
assert(#top.rows[1]==originalCount+1 and not duplicate.hidden)
assert(table.remove(top.rows[1])==duplicate)
B.Context(holder,top,1,nil,2)
assert(popup:IsShown() and popup.anchor~=holder)
holder:Hide()
assert(popup:IsShown())
pick('Add space')
holder:Show()
local spacer=top.rows[1][2]
assert(spacer.id=='space' and spacer.width==8)
B.Context(holder,top,1,spacer,3)
pick('Widget options')
line('Spacer width').action:Click()
pick('24')
enter('Spacer width','128')
local before=refreshes
enter('Spacer width','129')
assert(spacer.width==128 and refreshes==before and #messages>0)
B.Context(holder,top,1,spacer,3)
pick('Hide')
assert(top.rows[1][2]==spacer and spacer.hidden)
B.Context(holder,top,1,spacer,3)
pick('Bar')
pick('Add divider')
assert(top.rows[1][3].id=='divider')

local bags=top.rows[1][1]
assert(bags.id=='bags')
B.Context(holder,top,1,bags)
pick('Display')
assert(not frame.map)
line('Display').action:Click()
pick('Label only')
assert(bags.display=='label')
local custom=line('Custom label')
custom.input:SetText('Packing')
assert(custom.measure:GetText():find('42 UI units',1,true))
custom.input:Fire('OnEnterPressed')
assert(bags.label=='Packing')
line('Custom label').action:Click()
assert(bags.label==nil)
line('Display').action:Click()
pick('Use bar default')
assert(bags.display==nil)
line('Value').action:Click()
pick('Free / total')
assert(bags.value)
B.Context(holder,second,1,nil,1)
pick('Add widget')
assert(popup.options.columns==2)
pick('Move Bags')
assert(second.rows[1][1]==bags and top.rows[1][1]~=bags and bags.value)
B.Context(holder,second,1,bags)
pick('Move to bar')
pick('Top')
assert(top.rows[1][#top.rows[1]]==bags)
B.Context(holder,top,1,bags)
pick('Move bar to')
pick('Right')
assert(top.edge=='RIGHT')
B.Context(holder,top,1,nil)
pick('Move bar to')
pick('Top')
assert(top.edge=='TOP')
B.Context(holder,top,1,bags)
pick('Hide bar')
assert(not top.enabled)
B.OpenSettings(top)
frame.add:Click()
assert(top.enabled)
line('Reveal on hover').action:Click()
assert(top.hover and not top.reserve)
line('Reveal on hover').action:Click()
assert(not top.hover and top.reserve)
frame.edges.LEFT:Click()
frame.add:Click()
local inner=db.bars[3]
assert(inner.theme=='glass')
B.OpenSettings(top)
line('Move to edge').action:Click()
pick('Swap with Bottom')
assert(top.edge=='TOP' and second.edge=='BOTTOM')
pick('Confirm swap')
assert(top.edge=='BOTTOM' and second.edge=='TOP' and inner.edge=='LEFT')

frame.edges.RIGHT:Click()
local count=#db.bars
for _,name in ipairs({'Default strip','Utility rail','Leveling strip'}) do
    frame.edges.RIGHT:Click()
    local presetsButton
    for _,candidate in ipairs(frames) do
        if candidate.parent==frame and candidate:GetText()=='Presets' then presetsButton=candidate end
    end
    presetsButton:Click()
    pick(name)
    assert(menu('Apply to') and #db.bars==count)
    pick('Cancel')
end
for _,candidate in ipairs(frames) do
    if candidate.parent==frame and candidate:GetText()=='Presets' then candidate:Click();break end
end
pick('Leveling strip')
pick('Apply preset')
assert(#db.bars==count+1 and db.bars[#db.bars].edge=='RIGHT')
assert(top.edge=='BOTTOM' and second.edge=='TOP' and inner.edge=='LEFT')

frame.tabs.General:Click()
B.ApplyEdges({},true,true,true)
line('Hide native backpack button').action:Click()
assert(db.hideBags)
line('PlayerFrame').action:Click()
assert(db.ignore.PlayerFrame)
assert(db.replaceZone)
line('Replace minimap zone title').action:Click()
assert(not db.replaceZone)
line('Replace minimap zone title').action:Click()
assert(db.replaceZone)
frame.edges.BOTTOM:Click()
B.OpenSettings(top)
B.Context(holder,top,1,nil)
pick('Arrange')
assert(arrangements==1 and editing)

-- A renderer-owned drag moves the selected object before asking for a redraw.
B.OpenSettings(top,1,bags)
local moved=table.remove(top.rows[1],#top.rows[1])
assert(moved==bags)
table.insert(inner.rows[1],bags)
B.UpdateEditor()
assert(frame.edges.LEFT:GetText():find('> Left',1,true) and line('Bags').action:GetText()=='Back to contents')
line('Display').action:Click()
assert(popup:IsShown())
local blocked=refreshes
combat=true
for _,candidate in ipairs(frames) do
    if candidate.event=='PLAYER_REGEN_DISABLED' then candidate:Fire('OnEvent',candidate.event) end
end
assert(not frame:IsShown() and not popup:IsShown())
assert(B.OpenSettings()==nil and B.Context(holder,inner,1,bags)==nil and refreshes==blocked)
combat=false
assert(B.OpenSettings()==frame)
frame.edges.RIGHT:Click()
frame.remove:Click()
pick('Remove bar')
assert(#db.bars==3 and frame.add:GetText()=='Add bar')
frame.close:Click()
assert(not frame:IsShown())

local otherConfigButton=CreateFrame('Button',nil,UIParent)
E.ResourceChoiceMenu(otherConfigButton,{{label='Other settings',value=1}},nil,noop)
B.CloseEditor()
assert(popup:IsShown() and popup.anchor==otherConfigButton)
popup:Hide()

print('StormBar editor checks passed')

-- Drive the real main controls, floating editor and renderer together.
methods.RegisterForDrag,methods.SetGradientAlpha,methods.GetScript=noop,noop,function(self,key)return self.scripts[key]end
function wipe(t)for k in pairs(t)do t[k]=nil end end
function UnitAffectingCombat()return combat end
function GetTime()return 10 end
local vehicle,bound=false,false
function UnitHasVehicleUI()return vehicle end
function B.HasBagBinding()return bound end
function E.ModuleEnabled(module)return module=='stormbar' and db.enabled end
function E.CPA.Get(_,key)return db[key] end
E.CPA.schemas,E.CPA.modules,E.CPA.Font={},{},noop
function E.CPA.RegisterModule(id,object,schema)E.CPA.schemas[id]=schema;E.CPA.modules[id]=object end
EpochModsStormscionDB={}
dofile(here..'epoch-mods-ui-controls.lua')
dofile(here..'epoch-mods-ui-search.lua')
dofile(here..'epoch-mods-config.lua')
dofile(here..'epoch-mods-stormbar-view.lua')
dofile(here..'epoch-mods-stormbar-interact.lua')
dofile(here..'epoch-mods-stormbar-runtime.lua')
local function fire(event,unit)
    for _,f in ipairs(frames)do if f.events[event] then f:Fire('OnEvent',event,unit) end end
end
local bar=B.NewBar()
local zone,menuWidget,bagWidget={id='zone',anchor='center'},{id='menu',anchor='right'},{id='bags',anchor='left'}
bar.rows[1]={zone,menuWidget,bagWidget}
db.enabled,db.bars,db.hideMenu,db.hideBags,db.replaceZone=false,{bar},false,false,false
fire('PLAYER_LOGIN')
local page=CreateFrame('Frame',nil,UIParent)
page:SetWidth(720)
local window=CreateFrame('Frame',nil,UIParent)
window.pages={[30]=page};window.selectedTab=30;window.content=page;window.UpdateScrollRange=noop
window.scroll=CreateFrame('ScrollFrame');window.scroll:SetSize(720,420)
E.configWindow=window
E.BuildCPAPage(page,30)
local main={}
for _,row in ipairs(page.controls)do main[row.field.key or row.field.method]=row.input end
assert(main.Customize:IsShown() and not main.hideMenu.enabled)
main.Customize:Click()
assert(frame:IsShown() and not db.enabled)
frame.master:Click()
frame.tabs.General:Click()
local function both(key,enabled,saved,effective)
    local state=B.ReplacementState(key)
    local field=main[key]
    local floating=line(field.label:GetText()).action
    assert(state.saved==saved and state.effective==effective,key..' effective state')
    assert(field:GetChecked()==saved and field.enabled==enabled,key..' main')
    assert(floating.enabled==enabled and (floating:GetText()~='Off')==saved,key..' floating')
end
both('hideMenu',true,false,false)
main.hideMenu:SetChecked(true);main.hideMenu:Click()
both('hideMenu',true,true,true)
menuWidget.hidden=true;B.Refresh()
both('hideMenu',true,true,false)
assert(MainMenuMicroButton:IsShown())
line('Replace game menu shortcut').action:Click()
both('hideMenu',false,false,false)
assert(not B.SetReplacement('hideMenu',true) and not db.hideMenu)
menuWidget.hidden=false;bar.hover=true;B.Refresh()
both('hideMenu',false,false,false)
bar.hover=false;B.Refresh()
line('Replace game menu shortcut').action:Click()
local nativeMenu=GameMenuFrame
GameMenuFrame=nil;B.Refresh()
both('hideMenu',true,true,false)
assert(MainMenuMicroButton:IsShown())
GameMenuFrame=nativeMenu
menuWidget.display,menuWidget.label='label',string.rep('W',32)
UIParent:SetWidth(200);B.Refresh()
both('hideMenu',true,true,false)
assert(MainMenuMicroButton:IsShown())
menuWidget.display,menuWidget.label=nil,nil
UIParent:SetWidth(1024);B.Refresh()
both('hideMenu',true,true,true)
vehicle=true;fire('UNIT_ENTERED_VEHICLE','player')
both('hideMenu',true,true,false)
vehicle=false;fire('UNIT_EXITED_VEHICLE','player')
both('hideMenu',true,true,true)
table.remove(bar.rows[1],3);B.Refresh()
both('hideBags',false,false,false)
bound=true;fire('UPDATE_BINDINGS')
line('Hide native backpack button').action:Click()
both('hideBags',true,true,true)
bound=false;fire('UPDATE_BINDINGS')
both('hideBags',true,true,false)
main.hideBags:SetChecked(false);main.hideBags:Click()
both('hideBags',false,false,false)
line('Replace minimap zone title').action:Click()
both('replaceZone',true,true,true)
bar.edge='LEFT';B.Refresh()
both('replaceZone',true,true,false)
bar.edge='TOP';zone.display='icon';B.Refresh()
both('replaceZone',true,true,false)
zone.display=nil;UIParent:SetWidth(90);B.Refresh()
both('replaceZone',true,true,false)
UIParent:SetWidth(1024);B.Refresh()
both('replaceZone',true,true,true)
bar.combat='dim';B.Refresh()
combat=true;fire('PLAYER_REGEN_DISABLED')
assert(not frame:IsShown() and B.ReplacementState('replaceZone').effective)
assert(MainMenuMicroButton:IsShown() and not B.ReplacementState('hideMenu').effective)
main.hideMenu:SetChecked(false);main.hideMenu:Click()
assert(B.ReplacementState('hideMenu').queued and B.ReplacementState('hideMenu').status=='Applies after combat.')
combat=false;fire('PLAYER_REGEN_ENABLED')
for _,f in ipairs(frames)do if f.events.UPDATE_BINDINGS then f:Fire('OnUpdate')end end
assert(not B.ReplacementState('hideMenu').queued and MainMenuMicroButton:IsShown())
bar.combat=true;B.Refresh()
combat=true;fire('PLAYER_REGEN_DISABLED')
assert(not B.ReplacementState('replaceZone').effective and not MinimapZoneText.hidden)
combat=false;fire('PLAYER_REGEN_ENABLED')
B.OpenSettings(bar);frame.tabs.General:Click()
both('replaceZone',true,true,true)
frame.master:Click()
both('replaceZone',true,true,false)
assert(not db.enabled and not MinimapZoneText.hidden)
print('PASS: native controls agree across both editors, rendered edges, overflow, vehicles and combat')

-- Reuse the real search index and popup across a move, removal and explicit add.
local selected
E.OpenConfig=noop
E.ConfigNavigationOrder={E.GetConfigDestination('stormbar'),E.GetConfigDestination('automation')}
E.CPA.schemas.automation={noMaster=true,sections={{id='repair',title='Repairs',fields={
    {module='bags',key='vendorRepair.enabled',label='Repair at merchants'},
}}}}
window.pages[15]=CreateFrame('Frame')
window.ScrollTo=function(value)window.scrollOffset=value end
E.SelectConfigSection=function(module,section)selected=module..'/'..section;return true end
dofile(here..'epoch-mods-config-search.lua')
E.OpenConfig()
local function result(query,id)
    window.search:SetText(query)
    for _,r in ipairs(window.searchResults.rows)do
        if r.entry and r.entry.settingID==id then return r end
    end
    error('missing result '..id)
end
local widgetID='stormbar:widget:durability'
assert(result('rested progress','stormbar:widget:xp'))
assert(result('repair','bags:vendorRepair.enabled').entry.label=='Repair at merchants')
local display=result('repair',widgetID)
assert(display.entry.label=='Durability display')
display:Fire('OnClick','RightButton')
assert(EpochModsStormscionDB.favoriteSettings[widgetID])
result('favorites',widgetID):Click()
local choices=EpochModsResourceChoices
assert(choices:IsShown() and choices.filter:GetText()=='Durability' and #bar.rows[1]==2)
assert(#choices.options==1 and choices.options[1].disabled and choices.options[1].label:find('character window'))
choices.filter:SetText('queue')
assert(choices.options[1].disabled and choices.options[1].label:find('Dungeon Finder'))
choices.filter:SetText('no such widget')
assert(choices.options[1].heading)
choices.filter:Fire('OnEscapePressed')
assert(not choices:IsShown() and not db.enabled)
ToggleCharacter=noop
result('favorites',widgetID):Click()
assert(choices.options[1].label=='Add Durability')
choices.filter:Fire('OnEnterPressed')
local repair=bar.rows[1][3]
assert(repair.id=='durability' and not db.enabled)
local bottom=B.NewBar('BOTTOM');bottom.rows={{},{}}
db.bars[2]=bottom
B.MoveWidget(bar.rows[1],repair,bottom.rows[1],'right',1)
result('favorites',widgetID):Click()
assert(frame.edges.BOTTOM:GetText():find('> Bottom') and line('Only show below 20%'))
repair.hidden=true
result('favorites',widgetID):Click()
line('Hidden on this bar').action:Click()
assert(not repair.hidden)
B.Context(holder,bottom,1,repair)
local function clickChoice(label)
    for i,option in ipairs(choices.options)do
        if option.label==label then choices.buttons[i]:Click();return end
    end
    error('missing command '..label)
end
clickChoice('Display')
line('Progress').action:Click()
clickChoice('Bar line')
assert(repair.track=='barLine' and not db.enabled)
line('Progress').action:Click()
clickChoice('Off')
assert(not repair.track)
B.Context(holder,bottom,1,repair)
clickChoice('Open related settings')
assert(selected=='automation/repair' and not frame:IsShown())
table.remove(bottom.rows[1])
result('favorites',widgetID):Click()
assert(choices:IsShown() and #bottom.rows[1]==0 and choices.options[1].label=='Add Durability')
choices.filter:Fire('OnEscapePressed')
result('stormbar opacity','stormbar:opacity'):Click()
assert(line('Opacity (%)').input:IsShown())
result('combat visibility','stormbar:combat'):Click()
clickChoice('Dim to 20%')
assert(bottom.combat=='dim' and not db.enabled)
result('stormbar edge','stormbar:edge'):Click()
assert(choices:IsShown() and not choices.filter:IsShown())
E.HideChoiceMenu()
result('dungeon finder','stormbar:widget:dungeonfinder'):Click()
assert(choices.filter:GetText()=='Dungeon Finder' and choices.options[1].disabled)
E.HideChoiceMenu()
result('replacement menu','stormbar:hideMenu'):Click()
assert(selected=='stormbar/stormbar_tools' and not db.enabled)
db.bars={}
result('favorites',widgetID):Click()
assert(#db.bars==0 and choices:IsShown() and choices.options[1].disabled)
E.HideChoiceMenu()
frame.add:Click()
assert(#db.bars==1 and not db.enabled)
print('PASS: search, related settings, favorite recovery, filtered dependency reasons and direct controls')

do
    function SetPortraitTexture(texture,unit)
        assert(unit=='player')
        texture:SetTexture('Portrait1')
    end
    local xpBar=db.bars[1]
    xpBar.rows[1]={}
    db.enabled=true;B.Refresh()
    B.Context(holder,xpBar,1)
    clickChoice('Add widget')
    choices.filter:SetText('experience')
    assert(choices.options[1].label=='Add Experience' and choices.buttons[1].icon:GetTexture()==B.widgets.xp.icon)
    clickChoice('Add Experience')
    local xp=xpBar.rows[1][1]
    local tile=B.panels[1].pool[1]
    assert(xp.id=='xp' and xp.icon==nil and tile.icon:GetTexture()=='Portrait1')

    B.Context(tile,xpBar,1,xp)
    clickChoice('Icon')
    assert(choices.options[2].label=='Character portrait' and choices.options[2].checked)
    clickChoice('XP lettering')
    assert(xp.icon=='lettering' and tile.iconLettering:IsShown())
    B.Context(tile,xpBar,1,xp)
    clickChoice('Icon')
    assert(choices.options[3].checked)
    clickChoice('Sparkle')
    assert(xp.icon=='sparkle' and tile.icon:GetTexture()==B.widgets.xp.icon and not tile.iconLettering:IsShown())

    B.OpenSettings(xpBar,1,xp)
    assert(line('Icon').action:GetText()=='Sparkle')
    line('Icon').action:Click()
    clickChoice('Character portrait')
    assert(xp.icon==nil and tile.icon:GetTexture()=='Portrait1')
end
print('PASS: XP add-widget artwork, context icon selection and live editor reset')
