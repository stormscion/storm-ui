-- Exercise the editor through controls and right-click menus with 3.3.5a button methods.
local here=(arg and arg[0] or ''):match('^(.*[/\\])') or ''
local frames={}
local methods={}
local function noop() end
for _,method in ipairs({'SetPoint','ClearAllPoints','SetFrameStrata','SetFrameLevel',
    'SetJustifyH','SetTextColor','SetTexture','EnableMouse','EnableMouseWheel','SetScrollChild',
    'ClearFocus','SetMaxLetters'}) do methods[method]=noop end

function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetWidth() return self.width or 1 end
function methods:GetHeight() return self.height or 1 end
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
function methods:RegisterEvent(event) self.event=event end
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
    local frame=setmetatable({kind=kind,parent=parent,scripts={},shown=true,enabled=true},{__index=methods})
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
