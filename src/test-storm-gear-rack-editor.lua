local T=dofile('test-storm-gear-rack-fixture.lua')
UIMenus={}
local stage=arg[1]
local settings={enabled=true,trinkets=false}
T.E.Settings=function()return settings end
T.E.CPA.RegisterModule=function()end
dofile('epoch-mods-gear-rack.lua')
local host=T.E.GearRack
local optionUpdates=0
host.ApplySettings=function()optionUpdates=optionUpdates+1 end
host.WatchItemTooltip=function()end
local W={}
T.E.ConfigWidgets=W
local function control(parent,caption,kind,callback,width)
 local frame=CreateFrame(kind,nil,parent)
 frame:SetSize(width or 40,20);frame:SetText(caption)
 frame:SetScript('OnClick',callback)
 return frame
end
function W.dropdown(parent,caption,width,callback)return control(parent,caption,'Dropdown',callback,width)end
function W.editBox(parent,width)return control(parent,'','EditBox',nil,width)end
function W.button(parent,caption,width,callback)return control(parent,caption,'Button',callback,width)end
function W.checkbox(parent,caption,_,default,callback)
 local frame=control(parent,caption,'CheckButton',function(_,value)callback(value)end)
 frame.label=parent:CreateFontString()
 frame:SetChecked(default);return frame
end
function W.tip(control,description)control.description=description end
function T.E.ResourceChoiceMenu(_,entries,_,callback)T.menu={entries=entries,choose=callback}end
function StaticPopup_Show(kind)T.confirm=StaticPopupDialogs[kind]end
StaticPopupDialogs={}
T.items={[1200]={'A trinket','INVTYPE_TRINKET'},[1300]={'B trinket','INVTYPE_TRINKET',3}}
T.inventory[13]=T.link(1200)
T.bags[0][1]=T.link(1300)
ITEM_QUALITY_COLORS={[2]={r=.12,g=1,b=0},[3]={r=0,g=.44,b=.87}}
dofile('epoch-mods-quality-style.lua')
function GetNumMacroIcons()return 1 end
function GetMacroIconInfo()return 'INV_Misc_Gem_01'end
function GetInventorySlotInfo(name)return 0,'paperdoll/'..name end
GameTooltip={
 SetOwner=function(self,owner,anchor)self.owner,self.anchor=owner,anchor end, IsOwned=function(self,owner)return self.owner==owner end,
 GetOwner=function(self)return self.owner end,
 SetHyperlink=function(self,link)self.link=link end, SetInventoryItem=function(self,_,slot)self.worn=slot end,
 SetText=function(self,text)self.text=text end, AddLine=function()end, Show=function(self)self.shown=true end,
 Hide=function(self)self.owner=nil;self.shown=false end, IsShown=function(self)return self.shown end,
 ClearAllPoints=function(self)self.point=nil end, SetPoint=function(self,...)self.point={...}end,
 GetEffectiveScale=function()return 1 end, GetWidth=function(self)return self.width or 160 end, GetHeight=function()return 180 end,
 HookScript=function(self,event,callback)self[event]=callback end,
}
T.loadGearRack('Runtime',stage)
T.loadGearRack('Flyout',stage)
local R=T.E.GearRackRuntime
assert(R.SetActive(true)and not R.editor and not _G.ItemRack)
assert(R.SaveSet('Before opening',{[13]=1200}))
assert(host.EquipMinimapSet('Before opening')and not R.editor)
T.loadGearRack('Editor',stage)
assert(not R.editor and not _G.ItemRackOptFrame)

local function find(parent,caption,kind,index)
 for _,frame in ipairs(T.frames)do
  if frame:GetParent()==parent and (caption==nil or frame.text==caption)and (kind==nil or frame.kind==kind)then
   if not index or index==1 then return frame end
   index=index-1
  end
 end
 error('Missing control: '..tostring(caption))
end
local editor=R.GetEditor()
R.SelectEditorTab(2);editor:Show()
local sets=editor.views[2]
assert(sets:IsShown()and not editor.views[1]and not editor.views[4])
assert(find(sets,'Before opening','Dropdown'),'first opening selects the set equipped before the editor loaded')
R.DeleteSet('Before opening')
find(sets,'Before opening','Dropdown'):Fire('OnClick')
T.menu.choose(false)
find(sets,nil,'EditBox',1):SetText('Raid')
local hide=find(sets,'Hide from quick menu')
assert(hide.label.point[1]=='LEFT'and hide.label.point[2]==hide)
find(sets,'Set key'):Fire('OnClick')
assert(sets.keyboard and sets.events.PLAYER_REGEN_DISABLED)
sets:Fire('OnKeyDown','LALT')
assert(sets.keyboard)
T.alt=true
sets:Fire('OnKeyDown','R')
T.alt=false
assert(not sets.keyboard and not T.bindings['ALT-R'])
find(sets,'ALT-R'):Fire('OnClick')
sets:Fire('OnKeyDown','ESCAPE')
assert(not sets.keyboard)
find(sets,nil,'Button',1):Fire('OnClick')
local picker=find(sets,nil,'Frame')
assert(picker:IsShown())
local search=find(picker,nil,'EditBox')
search:SetText('gem')
search:Fire('OnTextChanged')
local shown=0
for _,button in ipairs(T.frames)do
 if button:GetParent()==picker and button.texturePath and button:IsShown()then
  shown=shown+1
  assert(button.texturePath==[[Interface\Icons\INV_Misc_Gem_01]])
  button:Fire('OnClick')
 end
end
assert(shown==1 and not picker:IsShown())
find(sets,'Save'):Fire('OnClick')
assert(R.Data().sets.Raid.equip[13]==R.ItemID(1200)and T.bindings['ALT-R'])
assert(R.Data().sets.Raid.icon==[[Interface\Icons\INV_Misc_Gem_01]])

local slots={}
for _,button in ipairs(T.frames)do if button:GetParent()==sets and button.slot then slots[button.slot]=button end end
local function assertGlow(button,quality)
 local icon=button.icon
 assert(icon.epochLootBorderActive,'known equipment quality uses a glow')
 local color=ITEM_QUALITY_COLORS[quality]
 for _,edge in ipairs(icon.epochLootBorder)do
  assert(edge.texture==[[Interface\Buttons\UI-ActionButton-Border]] and edge.blend=='ADD'and edge.layer=='OVERLAY')
  assert(edge.point[1]=='CENTER'and edge.point[2]==button and edge.point[4]==0 and edge.point[5]==0)
  assert(edge:GetAlpha()>0 and edge.color[1]==color.r and edge.color[2]==color.g and edge.color[3]==color.b)
 end
 assert(button.borderColor[4]==0,'the flat edge does not show through the glow')
end
local cell=slots[13]
assert(not cell.missing and not slots[17].missing)
T.inventory[13]=nil
editor:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED')
assert(cell.missing and cell.icon.color[2]<.4)
T.bags[0][2]=T.link(1200)
editor:Fire('OnEvent','BAG_UPDATE')
assert(not cell.missing and cell.icon.color[2]==1)
T.inventory[13],T.bags[0][2]=T.link(1200),nil
assertGlow(cell,2)
assert(not slots[17].icon.epochLootBorder,'empty slots have no quality glow')
assert(slots[1].point[4]==slots[15].point[4]and slots[1].point[4]<slots[10].point[4])
assert(slots[9].point[5]<slots[15].point[5]and slots[16].point[5]<slots[9].point[5])
assert(slots[1].icon.texture=='paperdoll/HeadSlot'and slots[4].icon.texture=='paperdoll/ShirtSlot')
assert(slots[17].icon.texture=='paperdoll/SecondaryHandSlot'and not slots[17].ignoredMark:IsShown())
assert(not slots[1].caption and slots[1]:GetWidth()==37 and slots[17]:GetWidth()==37 and slots[17].point[4]==144)
assert(slots[1].point[4]+slots[1]:GetWidth()<slots[10].point[4]and slots[1].icon.point[4]==-1)
assert(-slots[9].point[5]+slots[9]:GetHeight()<=editor:GetHeight(),'the larger slot column fits inside the backdrop')
assert(-slots[17].point[5]+slots[17]:GetHeight()<=editor:GetHeight(),'the weapon row fits inside the backdrop')
assert(find(sets,'Save').point[4]>slots[1].point[4]+slots[1]:GetWidth(),'the set controls sit between the slot columns')
assert(find(sets,nil,'EditBox').point[5]==find(sets,'Raid','Dropdown').point[5])
local cached=T.items[1200]
T.items[1200]=nil
R.RefreshEditor()
assert(sets.waitingForItem and not cell.link and not cell.icon.epochLootBorderActive)
T.items[1200]=cached
editor:Fire('OnEvent','GET_ITEM_INFO_RECEIVED',1200,true)
assert(cell.link)
assertGlow(cell,2)
T.E.FrameRectInUI=function(frame)
 if frame==UIParent then return 0,1280,0,720 end
 if frame==StormUIGearFlyout then return frame.testLeft or 211,frame.testRight or 252,310,401 end
 return frame.testLeft or 185,frame.testRight or 206,380,401
end
cell.hovered=true
cell:Fire('OnEnter')
assert(GameTooltip.worn==13)
sets:Fire('OnUpdate',.055)
assert(not StormUIGearFlyout or not StormUIGearFlyout:IsShown())
sets:Fire('OnUpdate',.05)
local flyout=assert(StormUIGearFlyout)
assert(flyout:IsShown()and flyout.point[3]=='TOPRIGHT'and math.abs(flyout.point[4]*flyout:GetEffectiveScale()-5)<.01)
assert(flyout:GetAlpha()==0 and flyout:GetScript('OnUpdate'),'hover starts a quick fade in')
flyout:Fire('OnUpdate',.045)
assert(flyout:GetAlpha()>.4 and flyout:GetAlpha()<.6)
flyout:Fire('OnUpdate',.046)
assert(flyout:GetAlpha()==1 and not flyout:GetScript('OnUpdate'))
assert(GameTooltip.anchor=='ANCHOR_NONE'and GameTooltip.point[4]+GameTooltip:GetWidth()<185)
cell.hovered=nil
cell:Fire('OnLeave')
sets:Fire('OnUpdate',.13)
flyout.hovered=true
sets:Fire('OnUpdate',.3)
assert(flyout:IsShown(),'the flyout remains open across the gap and over its items')
flyout.hovered=nil
sets:Fire('OnUpdate',.21)
assert(flyout:IsShown()and flyout:GetScript('OnUpdate'),'leaving starts a fade out')
flyout:Fire('OnUpdate',.05)
assert(flyout:GetAlpha()>.4 and flyout:GetAlpha()<.6)
flyout.hovered=true
sets:Fire('OnUpdate',.01);flyout:Fire('OnUpdate',.09)
assert(flyout:IsShown()and flyout:GetAlpha()==1,'crossing back into the menu reverses the fade')
flyout.hovered=nil
sets:Fire('OnUpdate',.21);flyout:Fire('OnUpdate',.11);sets:Fire('OnUpdate',.01)
assert(not flyout:IsShown()and not sets:GetScript('OnUpdate'))
cell.testLeft,cell.testRight=1244,1265
cell:Fire('OnClick','LeftButton')
assert(flyout.point[1]=='TOPRIGHT'and flyout.point[3]=='TOPLEFT'and flyout.point[4]<=-5,
 'at the screen edge the menu stays beside the slot')
R.CloseFlyout();cell.testLeft,cell.testRight=nil,nil
cell:Fire('OnClick','LeftButton')
local function option(item)
 for _,control in ipairs(T.frames)do
  if control:GetParent()==flyout and control:IsShown()and control.item and control.item.id==item then return control end
 end
end
local entry=assert(option(R.ItemID(1300)))
assertGlow(entry,3)
local wornEntry=assert(option(R.ItemID(1200)),'equipment can be selected directly in the Sets flyout')
assert(wornEntry.item.slot==13)
assertGlow(wornEntry,2)
T.bags[0][2]=T.link(1200)
T.bags[0][3]=T.link(1200,1)
local choices=R.Choices(13,true,false)
assert(#choices==3 and choices[1].id==R.ItemID(1200)and choices[2].id==R.ItemID(T.link(1200,1)),
 'an identical copy appears once while a distinct enchant remains selectable')
T.bags[0][2],T.bags[0][3]=nil,nil
GameTooltip.SetBagItem=function()end
R.Data().options.TooltipFollow=true
entry:Fire('OnEnter')
assert(GameTooltip.anchor=='ANCHOR_NONE'and GameTooltip.point[4]>=260,'item tooltip stays outside the menu')
cell.testLeft,cell.testRight=525,555
flyout.testLeft,flyout.testRight=560,760
GameTooltip.width=600
GameTooltip:OnSizeChanged()
assert(GameTooltip.point[5]==302,'wide tooltips move below the menu if neither side fits')
entry:Fire('OnLeave')
cell.testLeft,cell.testRight=nil,nil
flyout.testLeft,flyout.testRight=nil,nil
GameTooltip.width=nil
R.Data().options.TooltipFollow=false
entry:Fire('OnClick')
assert(not flyout:IsShown())
assertGlow(cell,3)
cell:Fire('OnEnter')
assert(GameTooltip.link=='item:'..R.ItemID(1300)..':0')
cell:Fire('OnLeave')
cell:Fire('OnClick','LeftButton')
local unequip=assert(option(0))
assert(not unequip.icon.epochLootBorderActive)
assert(unequip==find(flyout,nil,'Button',3)and unequip.icon.texture==[[Interface\Buttons\UI-GroupLoot-Pass-Up]],
 'Unequip uses the last button in the icon grid')
unequip:Fire('OnEnter')
assert(GameTooltip.text=='Unequip')
unequip:Fire('OnClick')
assert(cell.item==0 and not cell.icon.epochLootBorderActive and cell.borderColor[4]==1)
cell:Fire('OnClick','RightButton')
assert(cell.item==nil and cell.ignoredMark:IsShown())
cell:Fire('OnClick','RightButton')
assert(cell.item==0 and not cell.ignoredMark:IsShown()and cell.icon.texture=='paperdoll/Trinket0Slot')
cell:Fire('OnClick','LeftButton')
assert(option(R.ItemID(1200))):Fire('OnClick')
assert(cell.item==R.ItemID(1200)and T.inventory[13]==T.link(1200),
 'selecting worn gear updates the set draft without moving the item')
cell:Fire('OnClick','LeftButton')
assert(option(R.ItemID(1300))):Fire('OnClick')
find(sets,'Save'):Fire('OnClick')
assert(R.Data().sets.Raid.equip[13]==R.ItemID(1300)and T.inventory[13]==T.link(1200))
find(sets,'Equip'):Fire('OnClick');T.tick(5)
assert(T.inventory[13]==T.link(1300)and R.IsSetEquipped('Raid'))
T.inventory[7]=T.link(1400)
find(sets,'Unequip set'):Fire('OnClick');T.tick(5)
assert(not T.inventory[13]and T.inventory[7]==T.link(1400),'unequip leaves unrelated items equipped')
T.inventory[7]=nil
find(sets,'Equip'):Fire('OnClick');T.tick(5)
T.nativeBindings={G='ACTIONBUTTON1'}
find(sets,'ALT-R'):Fire('OnClick');sets:Fire('OnKeyDown','G');find(sets,'Save'):Fire('OnClick')
assert(T.bindings['ALT-R']and not T.bindings.G,'capture preserves the existing binding on a conflict')

cell.hovered=true;cell:Fire('OnEnter')
assert(sets:GetScript('OnUpdate'))
R.SelectEditorTab(4)
local queues=editor.views[4]
assert(queues:IsShown()and not sets:IsShown())
assert(not sets:GetScript('OnUpdate')and not flyout:IsShown(),'switching tabs cancels pending hover')
local toggle=find(queues,'Enable queue')
assert(toggle.label.point[2]==toggle and toggle.point[4]>find(queues,'Trinket 1'):GetWidth())
find(queues,'Add available item'):Fire('OnClick')
assert(flyout:IsShown())
assert(option(R.ItemID(1200))):Fire('OnClick')
assert(R.Data().queues[13].items[1]==R.ItemID(1200))
local row=find(queues,nil,'Frame')
assert(row.icon.item==R.ItemID(1200))
assertGlow(row.icon,2)
find(queues,'Enable queue'):Fire('OnClick',true)
assert(R.Data().queues[13].enabled)

R.SelectEditorTab(3)
local rules=editor.views[3]
find(rules,'Select equipment set','Dropdown',1):Fire('OnClick')
assert(T.menu.entries[1].label=='Raid')
T.menu.choose('Raid')
assert(R.Data().rules.mounted.set=='Raid'and R.Data().rules.mounted.enabled)
find(rules,'Has a buff','Dropdown'):Fire('OnClick')
T.menu.choose('zone')
find(rules,'Select equipment set','Dropdown',3):Fire('OnClick')
T.menu.choose('Raid')
find(rules,nil,'EditBox'):SetText('Dalaran')
find(rules,'Save rule'):Fire('OnClick')
assert(R.Data().customRules[1].kind=='zone'and R.Data().customRules[1].value=='Dalaran')
find(rules,'Delete rule'):Fire('OnClick')
assert(#R.Data().customRules==0)

R.SelectEditorTab(5)
local slotOptions=editor.views[5]
find(slotOptions,'Head','Dropdown'):Fire('OnClick')
T.menu.choose(16)
find(slotOptions,'Show floating slot button'):Fire('OnClick',true)
assert(StormUIGearSlot16:IsShown())
find(slotOptions,nil,'EditBox'):SetText('ALT-H')
find(slotOptions,'Save key'):Fire('OnClick')
assert(T.bindings['ALT-H']=='StormUIGearSlotBinding16')
find(slotOptions,'Clear'):Fire('OnClick')
assert(not T.bindings['ALT-H'])
find(slotOptions,'Main hand','Dropdown'):Fire('OnClick')
T.menu.choose(13)
assert(find(slotOptions,'Show floating slot button').enabled==false)
R.SelectEditorTab(1)
local trinkets=find(editor.views[1],'Show equipped trinkets')
assert(trinkets.point[4]>0 and trinkets.label.point[2]==trinkets)
find(editor.views[1],'Show equipped trinkets'):Fire('OnClick',true)
assert(settings.trinkets and optionUpdates==1)
R.SelectEditorTab(6)
local compare=editor.views[6]
find(compare,'Compare items in tooltips and bags'):Fire('OnClick',true)
assert(settings.comparisonEnabled)
find(compare,'Any role','Dropdown'):Fire('OnClick')
T.menu.choose('tank')
assert(settings.comparisonRole=='tank'and find(compare,'Tank','Dropdown'))
find(compare,'Currently worn','Dropdown'):Fire('OnClick')
T.menu.choose('Raid')
assert(settings.comparisonSet=='Raid'and find(compare,'Raid','Dropdown'))
R.SelectEditorTab(2)
T.items[1500],T.items[1600]={'Dagger','INVTYPE_WEAPON'},{'New arrows','INVTYPE_AMMO'}
T.bags[0][2],T.bags[0][3]=T.link(1500),T.link(1600)
assert(slots[0].icon.texture=='paperdoll/AmmoSlot')
slots[16]:Fire('OnClick','LeftButton')
assert(option(R.ItemID(1500))):Fire('OnClick')
slots[0]:Fire('OnClick','LeftButton')
assert(option(R.ItemID(1600))):Fire('OnClick')
find(sets,'Save'):Fire('OnClick')
assert(R.Data().sets.Raid.equip[16]==R.ItemID(1500)and R.Data().sets.Raid.equip[0]==R.ItemID(1600))
T.inventory[13],T.bags[0][1]=T.link(1200),T.link(1300)
T.combat=true
find(sets,'Raid','Dropdown'):Fire('OnClick')
T.menu.choose('Raid')
find(sets,'Equip'):Fire('OnClick');T.tick(6)
assert(T.inventory[16]==T.link(1500)and T.inventory[0]==T.link(1600)and T.inventory[13]==T.link(1200))
assert(R.queuedSet.name=='Raid'and T.messages[#T.messages]=='Raid queued until combat ends.')
find(sets,'Delete'):Fire('OnClick')
assert(not T.confirm and R.Data().sets.Raid)
T.combat=false
R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(6)
assert(T.inventory[13]==T.link(1300)and not R.queuedSet)
find(sets,'Delete'):Fire('OnClick');assert(T.confirm)
T.confirm.OnAccept()
assert(not R.Data().sets.Raid and not R.Data().rules.mounted)
editor:Hide();assert(not flyout:IsShown())
CharacterFrame=CreateFrame('Frame','CharacterFrame',UIParent)
CHARACTERFRAME_SUBFRAMES={'PaperDollFrame'}
function PanelTemplates_SetNumTabs(frame,count)frame.numTabs=count end
function PanelTemplates_SetTab(frame,id)frame.selectedTab=id end
function PanelTemplates_TabResize()end
function ToggleCharacter(name)CharacterFrame:Show();_G[name]:Show()end
local frameXML=io.open('research-native-loot/patch-D-UIParent.lua')
if frameXML then
 local nativeUI=frameXML:read('*a');frameXML:close()
 local first=assert(nativeUI:find('function CloseMenus()',1,true))
 local last=assert(nativeUI:find('function UpdateUIPanelPositions',first,true))
 assert(loadstring(nativeUI:sub(first,last-1)))()
end
function HideUIPanel(frame)frame:Hide()end
dofile('epoch-mods-gear-rack-character.lua')
assert(T.E.GearRack.OpenCharacterOptions(editor,6)and compare:IsShown())
assert(find(compare,'Saved set unavailable','Dropdown'))
assert(T.E.GearRack.OpenCharacterOptions(editor,2))
local body=editor:GetParent()
assert(body.point[5]==-71 and editor:GetHeight()+16==body:GetHeight())
local gearPane=StormUIGearRackCharacterPane
assert(editor.point[2]==gearPane and not body.backdrop,'Sets uses the exposed stock pockets')
local function checkPocket(slot,x,y)
 local cell=slots[slot]
 assert(cell:GetWidth()==37 and cell:GetHeight()==37)
 assert(editor.point[4]+cell.point[4]==x and -(editor.point[5]+cell.point[5])==y)
end
for row,slot in ipairs({1,2,3,15,5,4,19,9})do checkPocket(slot,21,74+(row-1)*41)end
for row,slot in ipairs({10,6,7,8,11,12,13,14})do checkPocket(slot,305,74+(row-1)*41)end
for slot=16,18 do checkPocket(slot,122+(slot-16)*42,385)end
assert(find(sets,'New set','Dropdown').point[4]>38)
assert(find(sets,nil,'EditBox').point[4]+find(sets,nil,'EditBox'):GetWidth()<285)
assert(T.E.GearRack.OpenCharacterOptions(editor,4))
assert(body.uiRole=='inset'and body.backdrop.bgFile==[[Interface\Buttons\WHITE8X8]])
assert(T.E.GearRack.OpenCharacterOptions(editor,2) and not body.backdrop)
assert(UIMenus[#UIMenus]=='StormUIEscapeWindow'and StormUIEscapeWindow:IsShown())
gearPane:Hide()
assert(CharacterFrame:IsVisible()and not StormUIEscapeWindow:IsShown(),'switching tabs releases Escape without closing the sheet')
gearPane:Show()
T.combat=true
if CloseMenus then
 assert(CloseMenus(),'FrameXML consumes the Escape key when Gear Rack is open')
else
 -- The public source package exercises the registered dismissal frame directly.
 _G[UIMenus[#UIMenus]]:Hide()
end
assert(not CharacterFrame:IsShown()and not editor:IsVisible(),'native Escape closes visible Gear Rack in lockdown')
T.combat=false

assert(R.SaveSet('Everyday',{[13]=1200})and R.BindSet('Everyday','ALT-Y'))
assert(R.SaveSet('Raid night',{[0]=1600,[13]=1300}))
local function pressSetKey()
 _G[assert(T.bindings['ALT-Y'])]:Fire('PreClick')
end
local function assertSelected(name)
 assert(find(sets,name,'Dropdown').value==name)
end
assert(host.OpenOptions(2))
R.Data().options.EquipOnSetPick=true
R.Data().options.EquipToggle=true
pressSetKey();T.tick(6)
assertSelected('Everyday')
assert(T.inventory[13]==T.link(1200),'following the hotkey selection must not trigger Equip on Set Pick')

host.CloseCharacterSheet()
assert(host.EquipMinimapSet('Raid night'));T.tick(6)
assertSelected('Everyday')
assert(host.OpenOptions(2))
assertSelected('Raid night')

local nameField=find(sets,nil,'EditBox',1)
slots[13]:Fire('OnClick','RightButton')
pressSetKey();T.tick(6)
assertSelected('Raid night')
assert(T.inventory[13]==T.link(1200)and slots[13].ignoredMark:IsShown())
nameField:SetText('Raid night copy')
assert(host.OpenOptions(4)and host.OpenOptions(2))
assertSelected('Raid night')
assert(nameField:GetText()=='Raid night copy')
find(sets,'Save'):Fire('OnClick')
assert(R.Data().sets['Raid night copy'].equip[13]==nil)
assertSelected('Everyday')

R.Data().options.EquipToggle=false
assert(R.SaveSet('Partial',{[13]=1300,[16]=0}))
T.combat=true
assert(host.EquipMinimapSet('Partial'));T.tick(6)
assert(T.inventory[16]==nil and T.inventory[13]==T.link(1200)and R.queuedSet)
assertSelected('Everyday')
assert(host.CancelMinimapSet())
T.combat=false
R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(6)
assertSelected('Everyday')

assert(R.SaveSet('Unavailable',{[13]=9999}))
T.combat=true
assert(host.EquipMinimapSet('Unavailable')and R.queuedSet)
T.combat=false
R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(6)
assert(not R.queuedSet and T.inventory[13]==T.link(1200))
assertSelected('Everyday')

T.combat=true
assert(host.EquipMinimapSet('Partial')and host.EquipMinimapSet('Raid night'));T.tick(6)
assert(R.queuedSet.name=='Raid night')
assertSelected('Everyday')
T.combat=false
R.driver:Fire('OnEvent','PLAYER_REGEN_ENABLED');T.tick(6)
assert(not R.queuedSet and T.inventory[13]==T.link(1300))
assertSelected('Raid night')

assert(R.SaveSet('Secure weapon',{[16]=1500})and R.BindSet('Secure weapon','ALT-W'))
EquipItemByName=function()end
T.combat=true
_G[assert(T.bindings['ALT-W'])]:Fire('PreClick');T.tick(6)
assert(R.queuedSet.name=='Secure weapon')
assertSelected('Raid night')
-- The secure macro is simulated by moving the weapon before the equipment event.
T.inventory[16]=T.link(1500)
R.driver:Fire('OnEvent','PLAYER_EQUIPMENT_CHANGED');T.tick(6)
assert(not R.queuedSet and R.IsSetEquipped('Secure weapon'))
assertSelected('Secure weapon')
T.combat=false
EquipItemByName=nil
print('Storm UI Gear Rack editor covers sets, queues, built-in and custom rules, and floating slots')
