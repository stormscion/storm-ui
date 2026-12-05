-- Compact first-run chooser. Configuration pages share the reversible draft.
do
local E=EpochModsStormscion;local S,W=E.Setup,E.ConfigWidgets
if not S or not W then return end
local HEIGHT=642
local TOOLBAR_WIDTH=512
local moduleIcons={
 general='INV_Misc_Gear_01',bags='INV_Misc_Bag_08',playerframe='INV_Misc_Head_Human_02',
 nameplates='Ability_Hunter_MarkedForDeath',auras='Spell_Holy_PowerWordShield',auraRows='Spell_Nature_HealingWay',resources='INV_Potion_76',
 healing='Spell_Holy_FlashHeal',alerts='Ability_Gouge',cooldowns='Spell_Nature_TimeStop',
 displays='INV_Misc_Coin_01',combatText='Ability_Warrior_BattleShout',actionbars='INV_Sword_04',experience='INV_Misc_Book_11',
 minimapControls='INV_Misc_Map_01',dungeonLoot='INV_Misc_TreasureChest_01',rings='INV_Jewelry_Ring_03',
 automation='INV_Staff_08',characterStats='INV_Misc_Book_11',mouseover='Spell_Nature_FarSight',
}
local function result(ok,message)if ok==false and message then E.Print(message)end;if S.Refresh then S.Refresh()end;return ok end
local function enable(button,value)if value then button:Enable()else button:Disable()end end
local function hideChooser()
 if S.window then S.closing=true;S.window:Hide();S.closing=false end
end
local tooltip=W.tip
local function itemLabel(item)
 if item.name then return item.name end
 local route=E.GetConfigDestination(item.page or item.id)
 return route and route.title or item.id
end
local function arrangeButton(parent,width,hint)
 local button=W.button(parent,'Arrange frames',width,function()result(S.StartArrangement())end)
 tooltip(button,hint)
 return button
end
local function showPresetReview(owner,mode)
 local panel=owner.presetReview
 if not panel then
  panel=CreateFrame('Frame',nil,owner);owner.presetReview=panel
  panel:SetSize(438,334);panel:SetPoint('CENTER',owner,'CENTER',0,-5)
  panel:SetFrameLevel(owner:GetFrameLevel()+12);panel:EnableMouse(true)
  panel:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12,
   insets={left=3,right=3,top=3,bottom=3}})
  panel:SetBackdropColor(.05,.055,.065,.99);panel:SetBackdropBorderColor(.59,.47,.31,.95)
  panel.title=W.text(panel,'',18,-14,16,400)
  panel.preserve=W.checkbox(panel,'Keep custom settings',-89,true,function(value)
   S.preservePreset=value;panel.Refresh()
  end)
  panel.preserve.label:SetWidth(355)
  tooltip(panel.preserve,'Keeps saved values that differ from the current preset defaults. Applies only the sections checked below.')
  panel.specialization=W.dropdown(panel,'General',215,function(anchor)
   local options={{value=0,label='General'}}
   for index,spec in ipairs(E.SpellRules and E.SpellRules.Specializations()or{})do
    local localized=GetTalentTabInfo and GetTalentTabInfo(index)
    options[#options+1]={value=index,label=localized or spec[1]}
   end
   E.ResourceChoiceMenu(anchor,options,S.specialization,function(value)S.specialization=value;panel.Refresh()end)
  end)
  panel.specialization:SetPoint('TOPLEFT',panel,'TOPLEFT',18,-48)
  panel.sectionRows={}
  for index,section in ipairs(S.presetGroups)do
   local check=W.checkbox(panel,section.label,-123-(index-1)*31,true,function(value)
    panel.sections[section.id]=value;panel.Refresh()
   end)
   check.label:SetWidth(370);panel.sectionRows[section.id]=check
  end
  panel.apply=W.button(panel,'Apply selected',133,function()
   if result(S.ApplyPreset(panel.mode,panel.sections,S.preservePreset))then panel:Hide()end
  end)
  panel.apply:SetPoint('BOTTOMRIGHT',panel,'BOTTOMRIGHT',-18,14)
  local cancel=W.button(panel,'Back',72,function()panel:Hide()end)
  cancel:SetPoint('BOTTOMLEFT',panel,'BOTTOMLEFT',18,14)
  function panel.Refresh()
   local plan=S.PresetPlan(panel.mode,S.preservePreset)
   local chosen,localized=E.ClassRecommendations and E.ClassRecommendations(S.specialization)
   if S.specialization>0 and GetTalentTabInfo then localized=GetTalentTabInfo(S.specialization)end
   panel.specialization:SetText(localized or chosen and chosen.label or 'General')
   panel.preserve:SetChecked(S.preservePreset~=false)
   local any=false
   for _,section in ipairs(plan or{})do
    local row=panel.sectionRows[section.id]
    local count=#section.changes
    local label=('%s  ·  %d changes'):format(section.label,count)
    if section.preserved>0 then label=label..('  ·  %d kept'):format(section.preserved)end
    row.label:SetText(label)
    enable(row,count>0)
    row:SetChecked(count>0 and panel.sections[section.id])
    any=any or count>0 and panel.sections[section.id]
   end
   enable(panel.apply,any and not InCombatLockdown())
  end
 end
 panel.mode=mode;panel.sections={}
 for _,section in ipairs(S.presetGroups)do panel.sections[section.id]=true end
 for _,preset in ipairs(S.presets)do
  if preset.id==mode then panel.title:SetText('Review '..preset.name..' preset');break end
 end
 panel.Refresh();panel:Show()
end
local function build()
 local f=CreateFrame('Frame','StormUISetup',UIParent);S.window=f;f:SetSize(824,HEIGHT);f.uiPopupBounds=true;f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true)
 f:SetPoint('TOP',UIParent,'TOP',0,-90);f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
 f:SetScript('OnDragStart',function(self)self:StartMoving()end);f:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 if E.CPA and E.CPA.SetBagPanelAppearance then E.CPA.SetBagPanelAppearance(f)
 else
  f:SetBackdrop({bgFile=[[Interface\RaidFrame\UI-RaidFrame-GroupBg]],edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],edgeSize=20})
 end
 local title=W.text(f,'Storm UI setup',20,-16,20,784);title:SetTextColor(.94,.81,.49)
 f.scope=W.checkbox(f,'Use as shared account profile',-52,false,function(value)S.shared=value;S.Refresh()end);f.scope.label:SetWidth(350)
 f.scope:ClearAllPoints();f.scope:SetPoint('TOPLEFT',f,'TOPLEFT',20,-52)
 f.scope.label:ClearAllPoints();f.scope.label:SetPoint('TOPLEFT',f,'TOPLEFT',44,-55)
 tooltip(f.scope,'Choose Character for this character only, or Shared to use these settings on characters assigned to the shared profile.')
 f.draft=W.text(f,'',420,-57,10,380);f.draft:SetJustifyH('RIGHT')
 local line=f:CreateTexture(nil,'ARTWORK');line:SetTexture('Interface\\Buttons\\WHITE8X8');line:SetVertexColor(.25,.4,.5,1);line:SetSize(784,1);line:SetPoint('TOPLEFT',f,'TOPLEFT',20,-84)
 f.rows={}
 f.presets={}
 for i,preset in ipairs(S.presets)do
  local card=E.CreateFocusChoice(f,253,36,true);f.presets[preset.id]=card
  card:SetPoint('TOPLEFT',f,'TOPLEFT',20+(i-1)*265,-94)
  card:SetScript('OnClick',function()showPresetReview(f,preset.id)end)
  tooltip(card,preset.tooltip)
 end
 f.presetUndo=W.button(f,'Undo preset',100,function()result(S.UndoPreset())end)
 f.presetUndo:SetPoint('TOPRIGHT',f,'TOPRIGHT',-20,-135)
 f.automationOptions=W.button(f,'Automation options',152,function()result(S.Configure('automation'))end)
 f.automationOptions:SetPoint('RIGHT',f.presetUndo,'LEFT',-8,0)
 tooltip(f.automationOptions,'Choose which merchant, bag and quest actions happen automatically.')
 local modes={{value='off',label='Off'},{value='essential',label='Essential'},{value='all',label='All'}}
 f.modes={}
 for index,kind in ipairs({'timer','icon'})do
  local name=kind=='timer'and'Bars' or'Icons'
  local b=W.dropdown(f,name,134,function(self)
   E.ResourceChoiceMenu(self,modes,S.ResourceDisplayMode(kind),function(value)S.ResourceDisplayMode(kind,value)end)
  end);b:SetPoint('TOPLEFT',f,'TOPLEFT',380+(index-1)*144,-403);f.modes[kind]=b
  tooltip(b,'Resources '..name..' in this setup. Essential keeps special timers and selected priority effects.')
 end
 f.selectedItem=S.items[2]or S.items[1]
 local viewport=CreateFrame('ScrollFrame',nil,f)
 viewport:SetPoint('TOPLEFT',f,'TOPLEFT',20,-162);viewport:SetSize(330,391)
 local content=CreateFrame('Frame',nil,viewport);content:SetSize(330,391);viewport:SetScrollChild(content)
 local scrollbar=CreateFrame('Slider',nil,f);scrollbar:SetSize(10,391);scrollbar:SetPoint('TOPLEFT',viewport,'TOPRIGHT',4,0)
 scrollbar:SetOrientation('VERTICAL');scrollbar:SetValueStep(1);W.sliderThumb(scrollbar,10,24)
 local y=0
 for _,item in ipairs(S.items)do
  local id=item.id
  if id~='automation'then
   local row=CreateFrame('Frame',nil,content);row:SetSize(328,25);row:SetPoint('TOPLEFT',content,'TOPLEFT',0,-y)
   y=y+26
   row.check=W.checkbox(row,itemLabel(item),0,false,function(value)f.selectedItem=item;result(S.SetEnabled(id,value))end)
   row.check:ClearAllPoints();row.check:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
   row.check.label:ClearAllPoints();row.check.label:SetPoint('TOPLEFT',row,'TOPLEFT',26,-4);row.check.label:SetWidth(270);row.check.label:SetHeight(18)
   if E.CreateFocusChoice then
    row.check.label:Hide()
    if row.check.SetHitRectInsets then row.check:SetHitRectInsets(0,0,0,0)end
    local choose=E.CreateFocusChoice(row,300,24,true);row.focus=choose;choose:SetPoint('TOPLEFT',row,'TOPLEFT',22,0)
    choose:SetScript('OnClick',function()f.selectedItem=item;S.Refresh()end)
    tooltip(choose,item.note)
   end
   f.rows[id]=row
  end
 end
 local range=math.max(0,y-viewport:GetHeight())
 content:SetHeight(math.max(y,viewport:GetHeight()));scrollbar:SetMinMaxValues(0,range);scrollbar:SetValue(0)
 scrollbar:SetScript('OnValueChanged',function(_,offset)viewport:SetVerticalScroll(offset)end)
 viewport:EnableMouseWheel(true);viewport:SetScript('OnMouseWheel',function(_,delta)
  scrollbar:SetValue(math.max(0,math.min(range,scrollbar:GetValue()-delta*52)))
 end)
 if range==0 then scrollbar:Hide()end
 f.configureFeature=W.button(f,'Configure',100,function()result(S.Configure(f.selectedItem.id))end)
 f.configureFeature:SetPoint('TOPLEFT',f,'TOPLEFT',380,-433)
 tooltip(f.configureFeature,'Open the selected feature settings in this draft.')
 f.arrangeFeature=W.button(f,'Preview in game',122,function()result(S.Preview(f.selectedItem.id))end)
 f.arrangeFeature:SetPoint('LEFT',f.configureFeature,'RIGHT',8,0)
 tooltip(f.arrangeFeature,'Show the selected feature in game and move it where supported.')
 f.inspectorTitle=W.heading(f,'',nil,380,-158,13)
 f.inspectorTitle:SetWidth(395)
 f.inspectorNote=W.text(f,'',380,-182,11,420);f.inspectorNote:SetHeight(38)
 if E.CreateConfigSample then
  f.sample=E.CreateConfigSample(f,420,117);f.sample:SetPoint('TOPLEFT',f,'TOPLEFT',380,-224)
  if E.AttachConfigPreviewControls then f.inspector=E.AttachConfigPreviewControls(f.sample)end
 end
 f.inspectorState=W.text(f,'',380,-377,10,420);f.inspectorState:SetHeight(31)
 f.status=W.text(f,'',20,-575,10,784);f.status:SetHeight(20)
 f.cancel=W.button(f,'Cancel',nil,function()S.Cancel(true)end);f.cancel:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',20,16)
 f.configure=W.button(f,'Back to configuration',nil,function()E.OpenConfig()end);f.configure:SetPoint('BOTTOM',f,'BOTTOM',0,16)
 f.arrange=arrangeButton(f,144,'Show enabled frames together. Drag the outlined frames, compact XP, action bars and unified backpack before saving.')
 f.arrange:SetPoint('RIGHT',f.configure,'LEFT',-12,0)
 f.finish=W.button(f,'Finish',nil,function()result(S.Finish())end);f.finish:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-20,16)
 f:SetScript('OnHide',function()
  -- UIParent/cinematics may hide a still-shown child. This is not dismissal.
  if f:IsShown()then return end
  if S.active and not S.closing then
   if S.autoWelcome and not S.WelcomeUIReady()then S.SuspendWelcome()else S.Cancel(true)end
  end
 end)
 local menus=UIMenus or UISpecialFrames or{}
 if not UIMenus then UISpecialFrames=menus end
 menus[#menus+1]='StormUISetup'
 f:Hide();return f
end
function S.Refresh()
 local f=S.window;if not f then return end
 local scale=math.min(E.GetConfigScale(),(UIParent:GetWidth()-24)/824,(UIParent:GetHeight()-24)/HEIGHT)
 f:SetScale(math.max(.1,scale));f.scope:SetChecked(S.shared)
 local draft=E.Profiles.draft
 enable(f.presetUndo,draft and draft.presetUndo and not InCombatLockdown())
 enable(f.automationOptions,not InCombatLockdown())
 if f.presetReview and f.presetReview:IsShown()then f.presetReview.Refresh()end
 f.draft:SetText(S.shared and'Shared profile - draft'or'Character profile - draft')
 f.status:SetText('Finish saves your choices. Cancel restores your previous settings.')
 for _,item in ipairs(S.items)do
  local row=f.rows[item.id]
  if row then
   local ok,message=S.Available(item.id)
   row.check:SetChecked(S.Enabled(item.id));enable(row.check,(ok or S.Enabled(item.id))and not InCombatLockdown())
   tooltip(row.check,ok and item.note or message)
   if row.focus then E.SetFocusChoice(row.focus,itemLabel(item),moduleIcons[item.id],nil,f.selectedItem==item)end
  end
 end
 local selected=f.selectedItem;local available,message=S.Available(selected.id)
 f.inspectorTitle:SetText(itemLabel(selected))
 enable(f.configureFeature,available and not InCombatLockdown())
 if selected.preview then
  enable(f.arrangeFeature,available and S.Enabled(selected.id)and not InCombatLockdown());f.arrangeFeature:Show()
 else f.arrangeFeature:Hide()end
 local note=selected.note
 if selected.id=='resources'and E.ClassBaseline and E.ClassBaseline().combo then
  note=note..' Setup includes a native-style combo point bar for your class.'
 end
 f.inspectorNote:SetText(available and note or message)
 f.inspectorState:SetText(available and(S.Enabled(selected.id)and'Enabled in this draft.'or'Off in this draft.')or'Unavailable')
 if f.sample then
  local id,section=selected.id
  if id=='actionbars'then section={id='action_layout'};id='actionBars'
  elseif id=='experience'or id=='characterStats'then
   section={id=id=='experience'and'experience'or'characterSheet'};id='interface'
  elseif id=='auraRows'then section={title='Setup aura rows'};id='auras'
  elseif id=='auras'then section={title='Buff and proc tracker',id='tracker_procs'}end
  if available and E.HasConfigSample(id,section)then
   f.sample:Show()
   if f.inspector then
    local draft=E.Profiles and E.Profiles.draft
    E.DisplayConfigInspector(f.inspector,id,section,draft and draft.data)
   else E.RenderConfigSample(f.sample,id,section)end
  else
   if f.inspector then f.inspector:Hide()end
   f.sample:Hide()
  end
 end
 for kind,b in pairs(f.modes)do
  local value=S.ResourceDisplayMode(kind)or'off'
  b:SetText((kind=='timer'and'Bars' or'Icons')..' · '..value);enable(b,S.Enabled('resources')and not InCombatLockdown())
  if selected.id=='resources'then b:Show()else b:Hide()end
 end
 for _,preset in ipairs(S.presets)do
  local card=f.presets[preset.id]
  E.SetFocusChoice(card,preset.name,preset.icon,preset.summary,S.lastPreset==preset.id)
  enable(card,not InCombatLockdown())
 end
 enable(f.finish,not InCombatLockdown())
 enable(f.arrange,not InCombatLockdown())
end
function E.OpenSetup(automatic)
 if S.globalLayout then S.ShowPreviewBack(S.previewBack and S.previewBack.feature);return false end
 if automatic and not E.Profiles.SetupRequired()then return false end
 local ok,message=S.Begin();if not ok then return result(ok,message)end
 if not S.window then
  S.closing=true;build();S.closing=false
 end
 S.ClosePreviews()
 if S.previewMoved then S.previewMoved=nil;E.Profiles.ApplySetup()end
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
 S.Refresh();S.window:Show();return true
end
local function bindFromLayout()
 local I=E.Interface
 if not(I and I.CanStartQuickBind and I.CanStartQuickBind())or S.bindingLayout then return end
 local feature=S.layoutFeature
 S.ClosePreviews(true)
 S.bindingLayout=true
 local function closed(resume)
  if not S.bindingLayout then return end
  S.bindingLayout=nil
  if not S.active then return end
  if resume and not InCombatLockdown()then result(S.Arrange(feature))
  else S.Cancel(false)end
 end
 if not I.StartQuickBind(closed)then closed(true)end
end
function S.ShowPreviewBack(id)
 if S.bindingLayout then return end
 hideChooser()
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
 if not S.previewBack then
  local f=CreateFrame('Frame',nil,UIParent);S.previewBack=f;f:SetWidth(TOOLBAR_WIDTH);f:SetPoint('TOP',UIParent,'TOP',0,-16);f:SetFrameStrata('FULLSCREEN_DIALOG')
  E.CPA.SetArrangementPanelAppearance(f)
  E.CPA.RegisterEscapeWindow(f,'StormUIArrangeEscape',function()
   if S.active then S.Cancel(false)end
  end)
  local back=W.button(f,'Back to setup',170,function()if S.globalLayout then result(S.Finish())else E.OpenSetup()end end);f.back=back
  back:SetSize(170,30);W.font(back:GetFontString(),13)
  f.bind=W.button(f,'Bind Mode',100,bindFromLayout)
  W.tip(f.bind,'Hover a slot and press a key to bind it. Done returns to the layout you were editing.')
  f.addBar=W.button(f,'Add bar',88,function(self)
   local I=E.Interface
   local choices=I.ActionBarAddChoices()
   if not choices or #choices==0 then return end
   E.ResourceChoiceMenu(self,choices,nil,function(page)
    I.AddActionBar(page)
    S.ShowPreviewBack(f.feature)
   end)
  end)
  W.tip(f.addBar,'Show an action bar and reveal its drag handle.')
  f.settings=W.button(f,'Configure',90,function()result(S.Configure(f.feature))end)
  f.cancel=W.button(f,'Cancel',90,function()S.Cancel(false);E.OpenConfig()end)
  f.hint=W.text(f,'',10,-42,10,TOOLBAR_WIDTH-20);f.hint:SetJustifyH('CENTER')
  f.moreHint=W.text(f,'Right-click to hide/show  ·  Drag corners to resize  ·  Shift-drop skips snapping',10,-58,10,TOOLBAR_WIDTH-20)
  f.moreHint:SetJustifyH('CENTER');f.moreHint:SetTextColor(.74,.8,.84)
  f.storm=W.checkbox(f,'Storm UI',-43,true,function(value)S.SetArrangementFilter('storm',value)end)
  f.blizzard=W.checkbox(f,'Blizzard frames',-43,false,function(value)S.SetArrangementFilter('native',value)end)
  f.groupFrames=W.checkbox(f,'Party & Raid',-43,false,function(value)S.SetArrangementFilter('groupFrames',value)end)
  f.combatText=W.checkbox(f,'Combat text',-43,false,function(value)S.SetArrangementFilter('combatText',value)end)
  f.filters={{f.storm,60},{f.groupFrames,85},{f.combatText,77},{f.blizzard,105}}
  for _,row in ipairs(f.filters)do
   local button=row[1]
   local label=button.label
   if label.GetStringWidth then row[2]=math.max(row[2],math.ceil(label:GetStringWidth())+4)end
   if label.SetWordWrap then label:SetWordWrap(false)end
   label:ClearAllPoints();label:SetPoint('LEFT',button,'RIGHT',5,0);label:SetWidth(row[2])
  end
 end
 local toolbar=S.previewBack
 toolbar.feature=id
 toolbar.back:SetText(S.globalLayout and'Lock layout'or'Back to setup')
 local I=E.Interface
 local bind=(S.layoutOverview or S.editingActions)and I and I.CanStartQuickBind and I.CanStartQuickBind()
 local choices=S.editingActions and I and I.ActionBarAddChoices and I.ActionBarAddChoices()
 local right=S.globalLayout and toolbar.cancel or id and toolbar.settings
 local width=toolbar.back:GetWidth()
 local last=toolbar.back
 local function place(button,visible)
  if not visible then button:Hide();return end
  button:ClearAllPoints();button:SetPoint('LEFT',last,'RIGHT',8,0);button:Show()
  last=button;width=width+8+button:GetWidth()
 end
 place(toolbar.bind,bind)
 place(toolbar.addBar,choices)
 if choices then enable(toolbar.addBar,#choices>0)end
 place(toolbar.cancel,right==toolbar.cancel)
 place(toolbar.settings,right==toolbar.settings)
 toolbar.back:ClearAllPoints();toolbar.back:SetPoint('TOPLEFT',toolbar,'TOPLEFT',(TOOLBAR_WIDTH-width)/2,-8)
 local hintTop=S.layoutOverview and -64 or -42
 local shortcutHeight=toolbar.moreHint.GetStringHeight and math.ceil(toolbar.moreHint:GetStringHeight())or 0
 toolbar:SetHeight(-hintTop+(S.layoutEditing and 23+math.max(15,shortcutHeight)or 23))
 toolbar.hint:ClearAllPoints();toolbar.hint:SetPoint('TOPLEFT',toolbar,'TOPLEFT',10,hintTop)
 toolbar.moreHint:ClearAllPoints();toolbar.moreHint:SetPoint('TOPLEFT',toolbar,'TOPLEFT',10,hintTop-15)
 if S.layoutEditing then toolbar.moreHint:Show()else toolbar.moreHint:Hide()end
 local filtersWidth=0
 for _,row in ipairs(toolbar.filters)do
  local button=row[1]
  local available=(button~=toolbar.groupFrames or E.GroupFramesLoader and E.GroupFramesLoader.Available())
   and (button~=toolbar.combatText or E.CombatTextLoader and S.Enabled('combatText'))
  if S.layoutOverview and available then
   button:Show();button.label:Show();filtersWidth=filtersWidth+button:GetWidth()+row[2]+12
  else button:Hide();button.label:Hide()end
 end
 local x=(TOOLBAR_WIDTH-filtersWidth+12)/2
 for _,row in ipairs(toolbar.filters)do
  local button=row[1]
  if button:IsShown()then
   button:ClearAllPoints();button:SetPoint('TOPLEFT',toolbar,'TOPLEFT',x,-42)
   x=x+button:GetWidth()+row[2]+12
  end
 end
 toolbar.storm:SetChecked(S.arrangeStorm~=false)
 toolbar.blizzard:SetChecked(not not S.arrangeNative)
 toolbar.groupFrames:SetChecked(not not S.arrangeGroupFrames)
 toolbar.combatText:SetChecked(not not S.arrangeCombatText)
 toolbar.hint:SetText(S.layoutEditing and'Drag to move  ·  Scroll to scale  ·  Click for settings'
  or id=='healing'and'Healing and absorb overlays use your draft colors.'
  or id=='bags'and'Drag to move. Scroll to scale. Drag the corner to change columns.'
  or id=='characterStats'and'The live stats panel docks to your character sheet.'
  or'Drag to move. Scroll to scale. Corner handles adjust size or rows.')
 toolbar:SetScale(math.min(E.GetConfigScale(),(UIParent:GetWidth()-24)/TOOLBAR_WIDTH));toolbar:Show()
end
function S.ShowFeatureSample(id,module,section)
 local sample=S.featureSample
 if not sample then
  sample=E.CreateConfigSample(UIParent,420,117);S.featureSample=sample
  sample:SetPoint('CENTER',UIParent,'CENTER',0,24);sample:SetFrameStrata('DIALOG')
 end
 sample:SetScale(E.GetConfigScale());E.RenderConfigSample(sample,module,section)
 sample:Show();S.ShowPreviewBack(id)
 return true
end
local beforeOpen=E.OpenConfig
E.OpenConfig=function(...)
 if S.globalLayout then S.ShowPreviewBack(S.previewBack and S.previewBack.feature);return false end
 if S.active and S.previewBack and S.previewBack:IsShown()then
  S.ClosePreviews()
  if S.previewMoved then S.previewMoved=nil;E.Profiles.ApplySetup()end
 end
 beforeOpen(...)
 local f=E.configWindow;local page=f and f.pages[1]
 if page and not page.setup then
  local capture=page.searchCapture;page.searchCapture=page.profileSearchGroup or capture
  page.setup=W.button(page,'Module setup...',nil,function()E.OpenSetup()end);page.setup:SetPoint('TOPLEFT',page,'TOPLEFT',258,-90)
  W.tip(page.setup,'Opens the module chooser for the active profile. Finish applies the choices; Cancel restores the previous configuration.')
  page.searchCapture=capture
 end
 if f and not f.setupReturn then
  f.setupReturn=W.button(f,'Back to setup',100,function()E.OpenSetup()end);f.setupReturn:SetPoint('TOPLEFT',f,'TOPLEFT',574,-12);W.font(f.setupReturn:GetFontString(),10)
  f.arrange=arrangeButton(f,132,'Unlocks enabled layouts and shows placement samples. Lock layout saves changes. Cancel restores the previous layout.')
  f.arrange:SetPoint('TOPLEFT',f,'TOPLEFT',178,-12)
  if InCombatLockdown()then f.arrange:Disable()end
  local previous=f:GetScript('OnHide')
  f:SetScript('OnHide',function(...)
   if previous then previous(...)end
   if f:IsShown()then return end
   if S.active and not S.closing then E.OpenSetup()end
  end)
 end
 if S.active and f then
  hideChooser();if S.previewBack then S.previewBack:Hide()end
  f.setupReturn:Show();f.reload:Disable()
 elseif f then f.setupReturn:Hide()end
end
end
