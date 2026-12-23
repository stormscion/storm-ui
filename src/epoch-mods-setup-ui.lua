-- Compact first-run chooser. Configuration pages share the reversible draft.
do
local E=EpochModsStormscion;local S,W=E.Setup,E.ConfigWidgets
if not S or not W then return end
local HEIGHT=642
local TOOLBAR_WIDTH=380
local moduleIcons={
 nearby='Ability_Hunter_EagleEye',general='INV_Misc_Gear_01',bags='INV_Misc_Bag_08',playerframe='INV_Misc_Head_Human_02',
 stormbar='INV_Misc_PocketWatch_01',
 nameplates='Ability_Hunter_MarkedForDeath',auras='Spell_Holy_PowerWordShield',auraRows='Spell_Nature_HealingWay',resources='INV_Potion_76',
 healing='Spell_Holy_FlashHeal',alerts='Ability_Gouge',cooldowns='Spell_Nature_TimeStop',
 displays='INV_Misc_Coin_01',combatText='Ability_Warrior_BattleShout',actionbars='INV_Sword_04',experience='INV_Misc_Book_11',
 minimapControls='INV_Misc_Map_01',dungeonLoot='INV_Box_01',rings='INV_Jewelry_Ring_03',
 questing='INV_Letter_15',groupFrames='INV_Misc_GroupLooking',itemrack='INV_Chest_Plate04',combatMeter='Ability_Warrior_SavageBlow',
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
function S.ReviewSummary(section)
 local lines,seen={},{}
 for _,change in ipairs(section.changes)do
  local id=change.path[1]
  if not seen[id]then
   local title=id=='conditionalColors'and 'Spell colors'or itemLabel({id=id})
   lines[#lines+1]=title
   seen[id]=#lines
  end
  if change.path[2]=='enabled'and #change.path==2 then
   lines[seen[id]]=lines[seen[id]]..(change.value and ' · On'or ' · Off')
  end
 end
 return #lines>0 and table.concat(lines,'\n')or 'Already matches your settings.'
end
function S.StormBarPreview(plan,sections)
 local current=E.Profiles.SetupValues().stormbar or {}
 local enabled=current.enabled
 for _,section in ipairs(plan or {})do
  if section.id=='frames' and sections.frames then
   for _,change in ipairs(section.changes)do
    if change.path[1]=='stormbar' and change.path[2]=='enabled' then enabled=change.value end
   end
  end
 end
 if not enabled then return 'StormBar off · Optional in Frames and layout' end
 if current.bars then return 'StormBar on · Keeps your saved bars and edges' end
 return 'StormBar · Compact top edge · Reserve space · Hide in combat',true
end
local function showPresetReview(owner,mode)
 local panel=owner.presetReview
 if not panel then
  panel=CreateFrame('Frame',nil,owner);owner.presetReview=panel
  panel:SetSize(438,364);panel:SetPoint('CENTER',owner,'CENTER',0,-5)
  panel:SetFrameLevel(owner:GetFrameLevel()+12);panel:EnableMouse(true)
  panel:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=12,
   insets={left=3,right=3,top=3,bottom=3}})
  panel:SetBackdropColor(.05,.055,.065,.99);panel:SetBackdropBorderColor(.59,.47,.31,.95)
  panel.title=W.text(panel,'',18,-14,16,400)
  panel.edge=panel:CreateTexture(nil,'BACKGROUND')
  panel.edge:SetPoint('TOPLEFT',panel,'TOPLEFT',18,-41);panel.edge:SetSize(402,23)
  panel.edge:SetTexture(.12,.18,.24,1)
  panel.edgeLabel=W.text(panel,'',23,-46,10,392)
  panel.preserve=W.checkbox(panel,'Keep custom settings',-119,true,function(value)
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
  panel.specialization:SetPoint('TOPLEFT',panel,'TOPLEFT',18,-78)
  panel.sectionRows={}
  for index,section in ipairs(S.presetGroups)do
   local check=W.checkbox(panel,section.label,-153-(index-1)*31,true,function(value)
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
   local preview,top=S.StormBarPreview(plan,panel.sections)
   panel.edgeLabel:SetText(preview)
   if top then panel.edge:Show()else panel.edge:Hide()end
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
    tooltip(row,S.ReviewSummary(section))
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
 local title=W.text(f,'Storm UI setup',20,-16,20,600);title:SetTextColor(.94,.81,.49)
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
 local scrollbar=CreateFrame('Slider',nil,f);E.UIControls.Scrollbar(scrollbar,10,391)
 scrollbar:SetPoint('TOPLEFT',viewport,'TOPRIGHT',4,0);scrollbar:SetValueStep(1)
 local y=0
 for _,item in ipairs(S.items)do
  local id=item.id
  if id~='automation'then
   local row=CreateFrame('Frame',nil,content);row:SetSize(328,25);row:SetPoint('TOPLEFT',content,'TOPLEFT',0,-y)
   y=y+26
   local choose=E.CreateFocusChoice(row,326,24,true)
   row.focus=choose;choose:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
   choose.title:SetWidth(248)
   if choose.title.SetWordWrap then choose.title:SetWordWrap(false)end
   if choose.SetHitRectInsets then choose:SetHitRectInsets(0,46,0,0)end
   choose:SetScript('OnClick',function()f.selectedItem=item;S.Refresh()end)
   tooltip(choose,item.note)
   row.check=E.CreateFocusToggle(row,choose)
   row.check:SetScript('OnClick',function()
    f.selectedItem=item
    result(S.SetEnabled(id,not S.Enabled(id)))
   end)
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
  f.sample=E.CreateConfigSample(f,420,117);f.sample.setupPreview=true;f.sample:SetPoint('TOPLEFT',f,'TOPLEFT',380,-224)
  if E.AttachConfigPreviewControls then f.inspector=E.AttachConfigPreviewControls(f.sample)end
 end
 f.inspectorState=W.text(f,'',380,-377,10,420);f.inspectorState:SetHeight(31)
 f.status=W.text(f,'',20,-575,10,784);f.status:SetHeight(20)
 f.cancel=W.button(f,'Cancel',nil,function()S.Cancel(true)end);f.cancel:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',20,16)
 f.configure=W.button(f,'Back to configuration',nil,function()E.OpenConfig()end);f.configure:SetPoint('BOTTOM',f,'BOTTOM',0,16)
 f.arrange=arrangeButton(f,144,'Show enabled frames together. Drag the outlined frames, compact XP, action bars and unified backpack before saving.')
 f.arrange:SetPoint('TOPRIGHT',f,'TOPRIGHT',-20,-14)
 f.finish=W.button(f,'Finish',nil,function()result(S.Finish())end);f.finish:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-20,16)
 f:SetScript('OnHide',function()
  -- UIParent/cinematics may hide a still-shown child. This is not dismissal.
  if f:IsShown()then return end
  if S.active and not S.closing then
   if S.autoWelcome and not S.WelcomeUIReady()then S.SuspendWelcome()else S.Cancel(true)end
  end
 end)
 f:Hide();E.CPA.RegisterEscapeWindow(f);return f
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
   E.SetFocusToggle(row.check,S.Enabled(item.id));enable(row.check,(ok or S.Enabled(item.id))and not InCombatLockdown())
   tooltip(row.check,ok and ((S.Enabled(item.id)and 'Disable 'or'Enable ')..itemLabel(item)..' in this draft.')or message)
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
  if id=='stormbar'or id=='general'or id=='dungeonLoot'or id=='itemrack'or id=='nearby'or id=='rings'or id=='mouseover'then section={id='setupExample',title=itemLabel(selected)}
  elseif id=='actionbars'then section={id='action_layout'};id='actionBars'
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
local alignmentChoices={
 {value='left',label='Align left edges'}, {value='centerX',label='Center horizontally'},
 {value='right',label='Align right edges'}, {value='top',label='Align top edges'},
 {value='centerY',label='Center vertically'}, {value='bottom',label='Align bottom edges'},
}
local function attachmentName(link)
 return type(link)=='table'and type(link.target)=='string'and link.target or false
end
local function comboControls(panel,current)
 local N=E.NativeLayout
 local box=CreateFrame('Frame',nil,panel);box:SetSize(198,111)
 W.text(box,'Combo points',0,0,11,135)
 local function update()
  local value=S.MoverComboPoints()
  for _,choice in ipairs(N.ComboAnchorChoices(value.anchor))do
   if choice.value==(value.anchor or 'portrait')then box.anchor:SetText(choice.label);break end
  end
  box.x:SetText(string.format('%g',value.x or 0));box.y:SetText(string.format('%g',value.y or 0))
  box.hidden:SetChecked(value.hidden==true)
 end
 local function edit(key,value)
  local owner=current()
  if not S.CanEditTargetCombo(owner)then return false end
  local saved=S.MoverComboPoints()
  local nextValue={anchor=saved.anchor,x=saved.x,y=saved.y,hidden=saved.hidden}
  nextValue[key]=value
  if key=='anchor'and saved.anchor=='legacy'and value~='legacy'then nextValue.x,nextValue.y=0,0 end
  local ok,message=S.SetMoverComboPoints(owner,nextValue)
  if result(ok,message)then update();return true end
  return false
 end
 box.anchor=W.dropdown(box,'Portrait arc',198,function(self)
  local owner=current();if not S.CanEditTargetCombo(owner)then return end
  local value=S.MoverComboPoints()
  E.ResourceChoiceMenu(self,N.ComboAnchorChoices(value.anchor),value.anchor or 'portrait',function(anchor)
   if current()==owner then edit('anchor',anchor)end
  end)
 end)
 box.anchor:SetPoint('TOPLEFT',box,'TOPLEFT',0,-18)
 for index,key in ipairs({'x','y'})do
  local x=(index-1)*101
  W.text(box,key:upper()..' offset',x,-52,10,53)
  local input=W.editBox(box,43,21);box[key]=input
  input:SetPoint('TOPLEFT',box,'TOPLEFT',x+53,-48)
  E.UIControls.BindNumber(input,function(value)
   local limit=N.ComboOffsetLimit
   return edit(key,math.max(-limit,math.min(limit,value)))
  end,update)
 end
 box.hidden=W.checkbox(box,'Hide combo points',-79,false,function(value)edit('hidden',value)end)
 box.hidden.label:SetWidth(166)
 box.reset=W.button(box,'Reset',55,function()
  local owner=current()
  if S.CanEditTargetCombo(owner)and result(S.SetMoverComboPoints(owner,{}))then update()end
 end)
 box.reset:SetPoint('TOPRIGHT',box,'TOPRIGHT',0,4)
 box.Refresh=update
 return box
end
local function openLayoutTools(anchor)
 local h=S.ArrangementMover()
 if not h or not E.ResourceChoiceMenu then return end
 local panel=S.layoutTools
 if panel and panel:IsShown()then panel:Hide();return end
 local function current()return panel:IsShown()and panel.owner==S.ArrangementMover()and panel.owner end
 if not panel then
  panel=CreateFrame('Frame',nil,UIParent);S.layoutTools=panel
  panel:SetWidth(222);panel:SetFrameStrata('FULLSCREEN_DIALOG');panel:SetClampedToScreen(true)
  E.CPA.SetArrangementPanelAppearance(panel)
  E.CPA.ConfigureArrangementPanel(panel)
  panel.title=W.text(panel,'Layout options',12,-10,11,178)
  panel.referenceChoice=W.dropdown(panel,'Align to screen',198,function(self)
   local owner=current();if not owner then return end
   local choices={{value=false,label='Screen'}}
   for _,entry in ipairs(E.LayoutMoverChoices())do
    if entry.value~=owner and E.LayoutMoverRect(entry.value)then choices[#choices+1]=entry end
   end
   E.ResourceChoiceMenu(self,choices,panel.reference,function(frame)
    if current()~=owner then return end
    panel.reference=frame
    for _,entry in ipairs(choices)do if entry.value==frame then self:SetText('Align to '..entry.label);break end end
   end)
  end)
  panel.align=W.dropdown(panel,'Align edges or centers',198,function(self)
   local owner=current();if not owner then return end
   E.ResourceChoiceMenu(self,alignmentChoices,nil,function(axis)
    if current()==owner then result(S.AlignMover(owner,panel.reference,axis))end
   end)
  end)
  panel.attach=W.dropdown(panel,'Attach to frame',198,function(self)
   local owner=current();if not owner then return end
   local N=E.NativeLayout
   local target=attachmentName(S.MoverLayoutValue(owner).attachment)
   local choices={{value=false,label='Free position'}}
   for _,entry in ipairs(E.LayoutMoverChoices())do
    local name=entry.value.nativeName
    if name and N.CanAttach(owner.nativeName,name)and E.LayoutMoverRect(entry.value)then
     choices[#choices+1]={value=name,label=entry.label}
    end
   end
   E.ResourceChoiceMenu(self,choices,target,function(value)
    if current()~=owner then return end
    local ok,message=S.SetMoverAttachment(owner,value)
    if result(ok,message)then
     for _,entry in ipairs(choices)do
      if entry.value==value then self:SetText(value and 'Attached to '..entry.label or 'Attach to frame');break end
     end
    end
   end)
  end)
  panel.visibility=W.dropdown(panel,'Default visibility',198,function(self)
   local owner=current();if not owner then return end
   local N=E.NativeLayout
   E.ResourceChoiceMenu(self,N.VisibilityChoices(owner.nativeName)or{},S.MoverLayoutValue(owner).visibilityRule or false,function(rule)
    if current()~=owner then return end
    if result(S.SetMoverVisibilityRule(owner,rule))then self:SetText(N.VisibilityLabel(rule))end
   end)
  end)
  W.tip(panel.attach,'Keep the current spacing and follow the chosen Blizzard frame. Choose Free position to detach.')
  W.tip(panel.visibility,'Show this frame only under the selected condition. The frame still follows its normal availability and manual Hide setting.')
  panel:HookScript('OnHide',function()panel.owner,panel.reference=nil,nil end)
 end
 panel.owner=h
 panel.title:SetText(E.LayoutMoverTitle());panel.referenceChoice:SetText('Align to screen')
 local N=E.NativeLayout
 local canAttach=N and N.CanAttachFrame and N.CanAttachFrame(h.nativeName)
 local canSetVisibility=N and N.VisibilityChoices and N.VisibilityChoices(h.nativeName)
 local y=-32
 local function row(button,visible)
  if not visible then button:Hide();return end
  button:ClearAllPoints();button:SetPoint('TOP',panel,'TOP',0,y);button:Show()
  y=y-button:GetHeight()-5
 end
 row(panel.referenceChoice,h.nudge);row(panel.align,h.nudge)
 if canAttach or canSetVisibility then
  local value=S.MoverLayoutValue(h)
  local target=attachmentName(value.attachment)
  local targetLabel=target
  if target then
   for _,entry in ipairs(E.LayoutMoverChoices())do
    if entry.value.nativeName==target then targetLabel=entry.label;break end
   end
  end
  panel.attach:SetText(target and 'Attached to '..targetLabel or 'Attach to frame')
  panel.visibility:SetText(N.VisibilityLabel(value.visibilityRule))
 end
 row(panel.attach,canAttach);row(panel.visibility,canSetVisibility)
 if S.CanEditTargetCombo and S.CanEditTargetCombo(h)then
  panel.combo=panel.combo or comboControls(panel,current)
  panel.combo.Refresh()
  row(panel.combo,true)
 elseif panel.combo then panel.combo:Hide()end
 panel:SetHeight(-y+7);panel:SetScale(E.GetConfigScale())
 if not panel.userPlaced then panel:ClearAllPoints();panel:SetPoint('TOPRIGHT',anchor,'BOTTOMRIGHT',0,-5)end
 E.CPA.ShowArrangementPanel(panel,h)
end
function S.RefreshLayoutTools()
 local f=S.previewBack
 if not f or not f.layoutOptions then return end
 local h=S.ArrangementMover()
 local N=E.NativeLayout
 local show=h and (h.nudge or N and N.VisibilityChoices and N.VisibilityChoices(h.nativeName))
 if show then
  f.layoutSelection:SetText(E.LayoutMoverTitle())
  if S.focused then f.layoutSelection:Hide()else f.layoutSelection:Show()end
  f.layoutOptions:Show()
 else f.layoutSelection:Hide();f.layoutOptions:Hide()end
 f:SetHeight(show and 84 or S.layoutEditing and 57 or 32)
 local offset=show and 32 or 5
 if f.focusButton then
  f.focusButton:ClearAllPoints();f.focusButton:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-6,offset)
 end
 f.focusName:ClearAllPoints();f.focusName:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',9,offset)
end
function S.ShowPreviewBack(id)
 if S.bindingLayout then return end
 hideChooser()
 if E.configWindow then S.closing=true;E.configWindow:Hide();S.closing=false end
 if not S.previewBack then
  local f=CreateFrame('Frame',nil,UIParent);S.previewBack=f;f:SetWidth(TOOLBAR_WIDTH);f:SetPoint('TOP',UIParent,'TOP',0,-16);f:SetFrameStrata('FULLSCREEN_DIALOG')
  E.CPA.SetArrangementPanelAppearance(f)
  E.CPA.RegisterEscapeWindow(f,function(self)
   if S.LeaveFocus and S.LeaveFocus()then return end
   if S.active then S.Cancel(false)else self:Hide()end
  end)
  local back=W.button(f,'Back to setup',104,function()if S.globalLayout then result(S.Finish())else E.OpenSetup()end end);f.back=back
  back:SetSize(104,22)
  f.bind=W.button(f,'Bind mode',78,bindFromLayout)
  W.tip(f.bind,'Hover a slot and press a key to bind it. Done returns to the layout you were editing.')
  f.addBar=W.button(f,'Add bar',70,function(self)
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
  f.cancel=W.button(f,'Cancel',64,function()S.Cancel(false);E.OpenConfig()end)
  f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
  f:SetScript('OnDragStart',function(self)self:StartMoving()end)
  local function stop(self)self:StopMovingOrSizing()end
  f:SetScript('OnDragStop',stop);f:HookScript('OnHide',stop)
  for i=0,2 do
   local line=f:CreateTexture(nil,'ARTWORK')
   line:SetTexture(.64,.71,.77,.85);line:SetSize(10,1);line:SetPoint('TOPLEFT',f,'TOPLEFT',9,-13-i*3)
  end
  f.help=CreateFrame('Button',nil,f)
  f.help:SetSize(20,22);f.help:SetPoint('TOPRIGHT',f,'TOPRIGHT',-4,-5)
  f.help:SetNormalFontObject(GameFontNormal);f.help:SetHighlightFontObject(GameFontHighlight);f.help:SetText('?')
  f.focusName=W.dropdown(f,'Choose frame',282,function(anchor)
   E.ResourceChoiceMenu(anchor,E.LayoutMoverChoices(),E.GetSelectedLayoutMover(),function(frame)
    if S.focused and frame:IsVisible()and not InCombatLockdown()then E.SelectLayoutMover(frame)end
   end)
  end)
  f.focusName:SetHeight(22);f.focusName:SetPoint('BOTTOMLEFT',f,'BOTTOMLEFT',9,5);f.focusName:Hide()
  W.tip(f.focusName,'Switch frames without leaving focus. Use arrows to move, or Shift and arrows for ten pixels.')
  f.moveHint=W.text(f,'Alt-click to focus   ·   Arrows to move',12,-34,11,278)
  f.moveHint:Hide()
  f.layoutSelection=W.text(f,'',12,-65,11,224)
  if f.layoutSelection.SetWordWrap then f.layoutSelection:SetWordWrap(false)end
  f.layoutOptions=W.button(f,'Layout options',116,openLayoutTools)
  f.layoutOptions:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-6,5)
  f.filters={}
  for _,entry in ipairs({{'storm','Storm UI'},{'groupFrames','Groups'},{'combatText','Combat text'},{'native','Blizzard'}})do
   local tab=CreateFrame('Button',nil,f)
   tab.scope=entry[1];tab:SetNormalFontObject(GameFontHighlightSmall);tab:SetText(entry[2])
   tab:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
   tab.line=tab:CreateTexture(nil,'ARTWORK');tab.line:SetTexture(1,.77,.28,1)
   tab.line:SetPoint('BOTTOMLEFT',tab,'BOTTOMLEFT',5,0);tab.line:SetPoint('BOTTOMRIGHT',tab,'BOTTOMRIGHT',-5,0);tab.line:SetHeight(2)
   tab:SetScript('OnClick',function(self)S.SetArrangementFilter(self.scope)end)
   f.filters[#f.filters+1]=tab
  end
 end
 local toolbar=S.previewBack
 if E.StormBar and E.StormBar.PositionToolbar then E.StormBar.PositionToolbar()end
 toolbar.feature=id
 toolbar.back:SetText(S.globalLayout and'Lock layout'or'Back to setup')
 local I=E.Interface
 local bind=(S.layoutOverview or S.editingActions or S.editingGearRack)and I and I.CanStartQuickBind and I.CanStartQuickBind()
 local choices=S.editingActions and I and I.ActionBarAddChoices and I.ActionBarAddChoices()
 local right=S.globalLayout and toolbar.cancel or id and toolbar.settings
 local width=toolbar.back:GetWidth()
 local last=toolbar.back
 local function place(button,visible)
  if not visible then button:Hide();return end
  button:ClearAllPoints();button:SetPoint('LEFT',last,'RIGHT',4,0);button:SetHeight(22);button:Show()
  last=button;width=width+4+button:GetWidth()
 end
 place(toolbar.bind,bind)
 place(toolbar.addBar,choices)
 if choices then enable(toolbar.addBar,#choices>0)end
 place(toolbar.cancel,right==toolbar.cancel)
 place(toolbar.settings,right==toolbar.settings)
 toolbar.back:ClearAllPoints();toolbar.back:SetPoint('TOPLEFT',toolbar,'TOPLEFT',(TOOLBAR_WIDTH-width)/2,-5)
 local count=0
 for _,tab in ipairs(toolbar.filters)do
  local available=(tab.scope~='groupFrames'or E.GroupFramesLoader and E.GroupFramesLoader.Available())
   and (tab.scope~='combatText'or E.CombatTextLoader and S.Enabled('combatText'))
  if S.layoutOverview and available then tab:Show();count=count+1 else tab:Hide()end
 end
 local x=6
 for _,tab in ipairs(toolbar.filters)do
  if tab:IsShown()then
   local active=tab.scope==(S.arrangementScope or 'storm')
   local span=(TOOLBAR_WIDTH-92)/count
   tab:ClearAllPoints();tab:SetSize(span,22);tab:SetPoint('TOPLEFT',toolbar,'TOPLEFT',x,-29)
   tab:SetNormalFontObject(active and GameFontNormalSmall or GameFontHighlightSmall)
   if active then tab.line:Show()else tab.line:Hide()end
   x=x+span
  end
 end
 if S.layoutEditing and not S.layoutOverview then
  toolbar.moveHint:Show()
 else toolbar.moveHint:Hide()end
 toolbar.focusName:Hide()
 if S.focused and S.RefreshFocus then S.RefreshFocus()end
 S.RefreshLayoutTools()
 W.tip(toolbar.help,S.layoutEditing and 'Select a frame for layout options. Alt-click to focus. Arrows move one pixel, Shift moves ten. Drag the grip to move this toolbar. Drag a frame to move it, scroll to scale, or drag a corner to resize. Click for settings, right-click to show or hide. Hold Shift when dropping to skip snapping.'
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
  f.setupReturn=W.button(f,'Back to setup',100,function()E.OpenSetup()end);f.setupReturn:SetPoint('TOPLEFT',f,'TOPLEFT',178,-12);W.font(f.setupReturn:GetFontString(),10)
  f.arrange=arrangeButton(f,132,'Unlocks enabled layouts and shows placement samples. Lock layout saves changes. Cancel restores the previous layout.')
  f.arrange:SetPoint('RIGHT',f.reload,'LEFT',-8,0)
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
