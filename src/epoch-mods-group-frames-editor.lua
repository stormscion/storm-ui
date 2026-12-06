do
local E=EpochModsStormscion
local C,G,L,S=E.CPA,E.GroupFrames,E.GroupFramesLoader,E.SpellRules
local arrange,tracking,draft
local editorBlock,activeEditor
local arrangementStatusHeight=17
local layoutNames={party='Party',raid='Raid',solo='Solo'}
local function widgets()return E.ConfigWidgets end
local function window(name,width,height,arrangementPanel)
 local f=CreateFrame('Frame',name,UIParent);f:SetSize(width,height)
 if arrangementPanel then C.SetArrangementPanelAppearance(f)
 else
  f:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],edgeSize=24})
  f:SetBackdropColor(.055,.06,.075,1)
 end
 f:SetFrameStrata('FULLSCREEN_DIALOG');f:SetClampedToScreen(true);f:EnableMouse(true)
 f:Hide();return f
end
local function closeEditor()
 if activeEditor then activeEditor:Hide()end
end
local function editorHidden(f)
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if E.HideSpellSearch then E.HideSpellSearch()end
 if E.HideConfigTooltip then E.HideConfigTooltip()end
 if activeEditor==f then activeEditor=nil;if editorBlock then editorBlock:Hide()end end
end
local function showEditor(f)
 if activeEditor and activeEditor~=f then closeEditor()end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 if E.HideSpellSearch then E.HideSpellSearch()end
 if E.HideConfigTooltip then E.HideConfigTooltip()end
 local owner=E.configWindow
 local level=owner and owner:GetFrameLevel()or 0
 if owner and owner:IsShown()then
  if not editorBlock then
   editorBlock=CreateFrame('Frame',nil,UIParent)
   editorBlock:SetFrameStrata('FULLSCREEN_DIALOG');editorBlock:EnableMouse(true);editorBlock:EnableMouseWheel(true)
   if owner.HookScript then owner:HookScript('OnHide',closeEditor)end
  end
  editorBlock:ClearAllPoints();editorBlock:SetAllPoints(owner);editorBlock:SetFrameLevel(level+20);editorBlock:Show()
 end
 f:ClearAllPoints();f:SetPoint('CENTER',owner or UIParent,'CENTER')
 f:SetScale(E.GetConfigScale and E.GetConfigScale()or 1)
 f:SetFrameLevel(level+25)
 activeEditor=f;f:Show()
end
local function action(f,label,width,x,y,callback)
 local b=widgets().button(f,label,width,callback);b:SetPoint('TOPLEFT',f,'TOPLEFT',x,y);return b
end
local mockNames={'Alyra','Brennan','Liora','Dorian','Mira','Arlen','Seren','Kara','Soren','Neth'}
local mockClass={'WARRIOR','PRIEST','DRUID','MAGE','ROGUE','PALADIN','HUNTER','SHAMAN','WARLOCK','WARRIOR'}
local hotDuration=15
local embeddedPreviews=setmetatable({},{__mode='k'})
local sampleDebuffs={
 [1]={'Magic',[[Interface\Icons\Spell_Shadow_AbominationExplosion]]},
 [2]={'Poison',[[Interface\Icons\Ability_Rogue_PoisonSting]]},
 [5]={'Curse',[[Interface\Icons\Spell_Shadow_CurseOfTounges]]},
 [6]={'Disease',[[Interface\Icons\Spell_Shadow_PlagueCloud]]},
}
-- Keep the wireframe outside the sample tiles and their threat glow.
local moverInset=4
local function hotEnd(now)
 return now+hotDuration-(now-draft.previewStart+5)%hotDuration
end
local function previewHots(opts,now,frozen)
 if not opts.showHots then return end
 local hots,seen={},{}
 for _,rule in pairs(G.Compile(opts).ids)do
  if rule.kind=='hot'and rule.icon and not seen[rule]then
   seen[rule]=true
   hots[#hots+1]={id=rule.id,key=rule.key,kind='hot',icon=rule.icon,priority=rule.priority,strip=rule.style~='icon',
    duration=hotDuration,expires=frozen and now+8 or hotEnd(now)}
  end
 end
 table.sort(hots,function(a,b)if a.priority==b.priority then return a.id<b.id end;return a.priority>b.priority end)
 return hots
end
local function sample(now,i,opts,hots,role,selfIndex)
 local values={hp=math.max(250,1000-i*57),max=1200,name=mockNames[i],class=mockClass[i],
  power=475,powerMax=500,powerType=i==1 and 1 or 0,heal=i==1 and 400 or 0,shield=i==2 and 220 or 0,
  aggro=i==1,dispel=i==1 and 'Magic' or nil,target=i==3,inRange=i~=5,
  combat=i==1}
 if opts.showRoles then values.role=(i==1 or i==10)and 'tank'or i==2 and 'healer'or nil end
 values.leader=opts.showLeader and i==1;values.loot=opts.showLootMaster and i==2
 if i==3 then values.dead=true;values.hp=0
 elseif i==4 then values.ghost=true;values.hp=0 end
 local debuff=sampleDebuffs[i]
 if debuff then
  values.debuff={{icon=debuff[2],debuffType=debuff[1],duration=16,expires=now+8,count=i==1 and 2 or 0}}
 end
 if i==1 then
  values.defensive={{icon=[[Interface\Icons\Ability_Warrior_ShieldWall]],kind='defensive',duration=12,expires=now+7}}
  values.hot=hots
 end
 if role==4 then
  values.expectedTank=i==1 or i==10
  values.threatStatus=values.expectedTank and 3 or i==2 and 2 or i==5 and 1 or 0
  if i==2 then values.combat=true end
 elseif role==3 then
  values.expectedTank=i==(selfIndex==1 and 2 or 1) or i==10 and selfIndex~=10
  values.threatStatus=values.expectedTank and 3 or i==5 and 2 or 0
  if opts.showRoles then values.role=values.expectedTank and 'tank' or i==2 and 'healer' or nil end
  if i==selfIndex then
   values.name='You';values.combat=true
   if opts.personalThreatWarning~=false then values.threat=86 end
  end
 end
 return values
end
function G.RenderConfigEmbedded(view,scene,profile,context)
 local container=view.groupFrameSample
 if not container then
  container=CreateFrame('Frame',nil,view);container:SetAllPoints(view);container.tiles={}
  view.groupFrameSample=container
 end
 local config=profile and profile.groupFrames or L.Settings()
 local options=setmetatable({}, {__index=config or C.defaults.groupFrames})
 context=context or 'party'
 local layout=options[context] or C.defaults.groupFrames[context]
 local height,powerHeight=layout.height
 if context=='party'then height,powerHeight=G.PartyGeometry(layout)end
 local now=GetTime()
 local role,hots=G.ResolveRolePreset(options),previewHots(options,now,true)
 local width=math.min(145,math.floor((view:GetWidth()-40)/3))
 for i=1,3 do
  local frame=container.tiles[i]
  if not frame then
   frame=CreateFrame('Frame',nil,container);frame.art=G.Tile(frame);container.tiles[i]=frame
  end
  frame:SetSize(width,math.min(58,height));frame:ClearAllPoints()
  frame:SetPoint('TOPLEFT',container,'TOPLEFT',14+(i-1)*(width+6),-42)
  G.Style(frame.art,width,nil,powerHeight,layout.barTexture)
  local model=sample(now,i,options,hots,role,1)
  if role==4 and i==3 then
   model.name,model.hp,model.dead,model.target=mockNames[5],890,nil,nil
   model.class,model.threatStatus=mockClass[5],1
  end
  if scene=='missing' and i==2 then
   model.prep={{icon=[[Interface\Icons\Spell_Holy_WordFortitude]],missing=true}}
  end
  G.Paint(frame.art,model,options,context,role,now)
 end
 container:Show()
 if not profile then
  local preview=embeddedPreviews[view] or {}
  preview.scene,preview.context=scene,context;embeddedPreviews[view]=preview
 else embeddedPreviews[view]=nil end
end
local function position(frame,x,y)
 frame:ClearAllPoints();frame:SetPoint('TOPLEFT',UIParent,'TOPLEFT',x-moverInset,y+moverInset)
end
local refresh
local layoutFields={width={48,245},height={21,76},gap={1,24},scale={50,160},
 powerHeight={0,G.MaxPartyPowerHeight},groupGap={1,36}}
local function setLayoutNumber(layout,key,value)
 local bounds=layoutFields[key]
 layout[key]=math.max(bounds[1],math.min(bounds[2],math.floor(value+.5)))
end
local function closeMoverMenu(frame)
 if E.Setup and E.Setup.CloseMoverMenu then E.Setup.CloseMoverMenu(frame)end
end
local function hideArrangement()
 draft=nil
 G.SetArrangementLayout()
 arrange:SetScript('OnUpdate',nil)
 wipe(arrange.hotTargets);wipe(arrange.threatTargets)
 arrange:Hide();arrange.options:Hide();arrange.mover:Hide();arrange.tankMover:Hide()
end
local function finish(save)
 if not draft or draft.shared then return end
 if save and InCombatLockdown()then return end
 if save then
  local cfg=L.Settings()
  cfg.party,cfg.raid,cfg.tanks=draft.party,draft.raid,draft.tanks
  L.ApplySettings()
  if E.Profiles and not E.Profiles.draft and E.Profiles.SaveCustom then E.Profiles.SaveCustom()end
 end
 hideArrangement()
 if E.RefreshConfigFooter then E.RefreshConfigFooter()end
 if E.OpenConfig and not InCombatLockdown()then E.OpenConfig();E.SelectConfigPage('groupFrames')end
end
local function editLocation(frame,layout)
 local left,top=frame:GetLeft(),frame:GetTop()
 if not(left and top)then return end
 if frame.liveScale then
  if not frame.dragLeft then return end
  layout.x=math.floor(layout.x+(left-frame.dragLeft)/frame.liveScale+.5)
  layout.y=math.floor(layout.y+(top-frame.dragTop)/frame.liveScale+.5)
 else
  local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
  layout.x=math.floor((left+moverInset)/scale-UIParent:GetLeft()+.5)
  layout.y=math.floor((top-moverInset)/scale-UIParent:GetTop()+.5)
 end
end
local function mover(label,lookup,tanks)
 local f=CreateFrame('Button',nil,UIParent)
 f:SetFrameStrata('HIGH');f:SetMovable(true);f:EnableMouse(true);f:SetClampedToScreen(true);f:RegisterForDrag('LeftButton')
 f:RegisterForClicks('LeftButtonUp','RightButtonUp')
 f:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Buttons\WHITE8X8]],edgeSize=1})
 f:SetBackdropColor(.12,.2,.25,.17);f:SetBackdropBorderColor(1,.78,.25,.8)
 f.title=f:CreateFontString(nil,'OVERLAY');f.title:SetPoint('BOTTOM',f,'TOP',0,3);C.Font(f.title,11,'OUTLINE');f.title:SetText(label)
 local function stopDragging(self)
  if not self.dragging then return end
  self:StopMovingOrSizing();self.dragging=nil
 end
 f:SetScript('OnDragStart',function(self)
  if not draft or InCombatLockdown()then return end
  closeMoverMenu(self)
  self.dragLeft,self.dragTop=self:GetLeft(),self:GetTop()
  self.dragging=true;self:StartMoving()
 end)
 f:SetScript('OnDragStop',function(self)
  stopDragging(self)
  if draft and not InCombatLockdown()then editLocation(self,lookup());refresh()end
  self.dragLeft,self.dragTop=nil,nil
 end)
 f:SetScript('OnHide',function(self)
  stopDragging(self);closeMoverMenu(self);self.dragLeft,self.dragTop=nil,nil
 end)
 f:EnableMouseWheel(true)
 f:SetScript('OnMouseWheel',function(_,steps)
  if not draft or InCombatLockdown()then return end
  local layout=draft[draft.context]
  setLayoutNumber(layout,'scale',layout.scale+steps*5);refresh()
 end)
 local function optionKey(option)
  if option=='tileGap'then return 'gap'end
  if option=='groupGap'and (tanks or draft.context~='raid')then return end
  if option~='gap'and option~='powerHeight'and layoutFields[option]then return option end
 end
 f.getOption=function(option)
  local key=draft and optionKey(option)
  if key then return draft[draft.context][key]end
 end
 f.setOption=function(option,value)
  local key=draft and optionKey(option)
  if key then setLayoutNumber(draft[draft.context],key,value)end
 end
 f.apply=refresh
 f.settingsModule,f.settingsSection='groupFrames','group_layout'
 if E.TrackLayoutMover then E.TrackLayoutMover(f,f.title,'groupFrames')end
 f:SetScript('OnClick',function(self,button)
  if not draft or self.dragging or InCombatLockdown()then return end
  if button=='RightButton'and E.Setup and E.Setup.ToggleMoverMenu then
   arrange.options:Hide()
   E.Setup.ToggleMoverMenu(self)
  elseif button=='LeftButton'or button=='RightButton'then
   closeMoverMenu(arrange.mover);closeMoverMenu(arrange.tankMover)
   if E.SelectLayoutMover then E.SelectLayoutMover(self)end
   arrange.options:Show()
  end
 end)
 return f
end
local function field(panel,label,key,y)
 y=y-arrangementStatusHeight
 local W=widgets()
 local edit=W.editBox(panel,68,24);edit:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-13,y)
 edit.label=W.text(panel,label,13,y-4,10,182)
 edit:SetNumeric(true)
 edit:SetScript('OnEnterPressed',function(self)
  local value=tonumber(self:GetText())
  if draft and value and not InCombatLockdown()then setLayoutNumber(draft[draft.context],key,value)end
  self:ClearFocus();refresh()
 end)
 edit:SetScript('OnEscapePressed',function(self)self:ClearFocus();refresh()end)
 panel.fields[key]=edit
end
local function switch(panel,key,label,y)
 local b=widgets().checkbox(panel,label,y-arrangementStatusHeight,false,function(value)
  draft[draft.context][key]=value
  refresh()
 end)
 panel.fields[key]=b
end
local function nameVisibilityField(panel,y)
 local W=widgets()
 local options={}
 for value,label in ipairs(L.NameVisibilityLabels)do options[value]={value=value,label=label}end
 local selector=W.dropdown(panel,'',157,function(button)
  if not draft or InCombatLockdown()then return end
  local layout=draft[draft.context]
  E.ResourceChoiceMenu(button,options,layout.nameVisibility,function(value)
   if not draft or InCombatLockdown()or draft[draft.context]~=layout then return end
   layout.nameVisibility=value
   refresh()
  end)
 end)
 y=y-arrangementStatusHeight
 selector:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-13,y)
 selector.label=W.text(panel,'Show player names',13,y-4,10,99)
 panel.fields.nameVisibility=selector
end
local function updateLayoutStatus(panel)
 local context=G.Context()
 local label=layoutNames[context]
 local cfg=L.Settings()
 local conflict=L.Conflict()
 local custom
 if context=='solo'then custom=cfg.enabled and cfg.solo and not conflict
 else custom=G.UsesLiveArrangement(context)end
 if custom then
  local preset=L.RolePresetNames[G.ResolveRolePreset(cfg)]
  label='Storm UI '..label..(preset and ' · '..preset or '')
 elseif context~='solo'then
  label=(conflict and 'Grid2 ' or 'Blizzard ')..label
 end
 panel.layoutStatus:SetText('Active layout: '..label)
end
local function makeOptions()
 local p=window('StormUIGroupArrangeOptions',276,394+arrangementStatusHeight,true)
 p:SetPoint('TOP',arrange,'BOTTOM',0,-6);p.fields={}
 p.title=widgets().text(p,'',12,-7,16,218)
 p.title:SetHeight(23);p.title:SetTextColor(1,.86,.56,1)
 p.layoutStatus=widgets().text(p,'',13,-30,10,249)
 p.layoutStatus:SetTextColor(.75,.78,.81,1)
 if E.ResourceConfigUI and E.ResourceConfigUI.Divider then E.ResourceConfigUI.Divider(p,'TOP',-33-arrangementStatusHeight,8,.72)end
 p:SetMovable(true);p:RegisterForDrag('LeftButton')
 if p.SetDontSavePosition then p:SetDontSavePosition(true)end
 p:SetScript('OnDragStart',function(self)self.moving=true;self:StartMoving()end)
 local function stopMoving(self)
  if self.moving then self:StopMovingOrSizing();self.moving=nil end
 end
 p:SetScript('OnDragStop',stopMoving)
 p:SetScript('OnHide',function(self)
  stopMoving(self)
  if E.HideChoiceMenu then E.HideChoiceMenu()end
  if E.HideConfigTooltip then E.HideConfigTooltip(self)end
 end)
 p:SetScript('OnShow',updateLayoutStatus)
 field(p,'Tile width','width',-39)
 field(p,'Tile height','height',-67)
 field(p,'Spacing','gap',-95)
 field(p,'Scale (%)','scale',-123)
 switch(p,'horizontal','Members grow horizontally',-157)
 switch(p,'hidePortrait','Hide native player portrait',-182)
 nameVisibilityField(p,-205)
 switch(p,'pets','Show party pets',-232)
 switch(p,'groupsVertical','Raid groups grow vertically',-232)
 field(p,'Power bar height (0 = off)','powerHeight',-258)
 field(p,'Raid group spacing','groupGap',-258)
 switch(p,'tanks','Separate assigned tanks',-289)
 switch(p,'keepTanks','Keep tanks in raid subgroups',-314)
 p.tankDirection=action(p,'',241,15,-347-arrangementStatusHeight,function()draft.tanks.horizontal=not draft.tanks.horizontal;refresh()end)
 local close=CreateFrame('Button',nil,p,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-3,-4)
 return p
end
local previewTiles={}
local function tickPreview(self,elapsed)
 self.hotElapsed=self.hotElapsed+elapsed
 if self.hotElapsed<.05 then return end
 self.hotElapsed=0
 local now=GetTime()
 local expires=hotEnd(now)
 for tile,strip in pairs(self.hotTargets)do
  strip.expires=expires
  G.PaintHotStrip(tile,strip,now)
 end
 local phase=(now-draft.previewStart)%8
 local value
 if phase<5 then value=75+phase*5 end
 for bar in pairs(self.threatTargets)do G.PaintThreatBar(bar,value)end
end
local function renderSamples(frame,l,raid,opts,role,hots,now)
 local count=raid and 10 or (l.showSelf and 5 or 4)
 local height,powerHeight=l.height,nil
 if not raid then height,powerHeight=G.PartyGeometry(l)end
 local dx=l.horizontal and l.width+l.gap or 0
 local dy=l.horizontal and 0 or -(height+l.gap)
 local regionW=l.horizontal and (dx*5-l.gap)or l.width
 local regionH=l.horizontal and height or ((-dy)*5-l.gap)
 local gx=raid and not l.groupsVertical and regionW+l.groupGap or 0
 local gy=raid and l.groupsVertical and -(regionH+l.groupGap)or 0
 local separateTank=raid and l.tanks and not l.keepTanks
 for i=1,count do
  local holder=previewTiles[i]
  if not holder then holder=CreateFrame('Frame',nil,frame);holder.art=G.Tile(holder);previewTiles[i]=holder end
  local j=i-1;local column=math.floor(j/5)
  holder:ClearAllPoints()
  holder:SetPoint('TOPLEFT',frame,'TOPLEFT',moverInset+dx*(j%5)+gx*column,-moverInset+dy*(j%5)+gy*column)
  holder:SetSize(l.width,height);G.Style(holder.art,l.width,nil,powerHeight,l.barTexture)
  local selfIndex=raid and 10 or 1
  local model=sample(now,i,opts,hots,role,l.showSelf and selfIndex or nil)
  if l.showSelf and i==selfIndex then model.name=UnitName('player');model.class=select(2,UnitClass('player'))end
  G.Paint(holder.art,model,opts,raid and 'raid'or 'party',role,now)
  local shown=draft.preview and (not raid or i~=selfIndex or l.showSelf)and(not separateTank or i~=1)
  G.Show(holder,shown)
  if shown and holder.art.hotAura then arrange.hotTargets[holder.art]=holder.art.hotAura end
  if shown and model.threat then arrange.threatTargets[holder.art.personalThreat]=true end
 end
 for i=count+1,#previewTiles do previewTiles[i]:Hide()end
 if not raid then
  if l.horizontal then regionW=dx*count-l.gap else regionH=-dy*count-l.gap end
 end
 frame:SetSize(regionW+gx+2*moverInset,regionH-gy+2*moverInset)
end
local function liveBounds(frame,group)
 if frame.dragging then return end
 local left,top,width,height,scale=G.ArrangementBounds(group)
 frame.liveScale=scale
 if not left then frame:Hide();return end
 frame:SetScale(1)
 position(frame,left-UIParent:GetLeft(),top-UIParent:GetTop())
 frame:SetSize(width+2*moverInset,height+2*moverInset)
 frame:Show()
end
local function renderTankSamples(t,l,opts,role,hots,now)
 position(t,draft.tanks.x,draft.tanks.y)
 local horizontal=draft.tanks.horizontal
 local width=horizontal and l.width*2+l.gap or l.width
 local height=horizontal and l.height or l.height*2+l.gap
 t:SetSize(width+2*moverInset,height+2*moverInset)
 t:SetScale(l.scale/100)
 for i=1,2 do
  local f=t.samples[i]
  if not f then f=CreateFrame('Frame',nil,t);f.art=G.Tile(f);t.samples[i]=f end
  local x=horizontal and (i-1)*(l.width+l.gap)or 0
  local y=horizontal and 0 or -(i-1)*(l.height+l.gap)
  f:ClearAllPoints();f:SetPoint('TOPLEFT',t,'TOPLEFT',moverInset+x,-moverInset+y);f:SetSize(l.width,l.height)
  local model=sample(now,i==1 and 1 or 10,opts,hots,role)
  if role==3 and opts.showRoles then model.role='tank' end
  G.Style(f.art,l.width,nil,nil,l.barTexture);G.Paint(f.art,model,opts,'raid',role,now)
  G.Show(f,draft.preview)
  if draft.preview and f.art.hotAura then arrange.hotTargets[f.art]=f.art.hotAura end
 end
end
function G.UpdateArrangementBounds()
 if not draft or InCombatLockdown()then return end
 if arrange.options:IsShown()then updateLayoutStatus(arrange.options)end
 if G.UsesLiveArrangement(draft.context)~=draft.live then refresh();return end
 if not draft.live then return end
 liveBounds(arrange.mover,draft.context)
 if draft.context=='raid' and draft.raid.tanks then liveBounds(arrange.tankMover,'tanks')
 else arrange.tankMover:Hide()end
end
refresh=function()
 if not draft then return end
 local raid=draft.context=='raid'
 local l=draft[draft.context]
 draft.live=G.UsesLiveArrangement(draft.context)
 if raid then arrange.party:UnlockHighlight();arrange.raid:LockHighlight()
 else arrange.raid:UnlockHighlight();arrange.party:LockHighlight()end
 arrange.preview:SetText(draft.live and 'Live frames' or draft.preview and 'Preview on' or 'Preview off')
 if draft.live then arrange.preview:Disable()else arrange.preview:Enable()end
 arrange.self:SetText(l.showSelf and 'Self shown' or 'Self hidden')
 arrange.mover.title:SetText(raid and 'Raid group' or 'Party group')
 wipe(arrange.hotTargets);wipe(arrange.threatTargets)
 G.Show(arrange.threatDemo,false)
 local t=arrange.tankMover
 G.SetArrangementLayout(draft.live and draft or nil)
 if draft.live then
  for _,holder in ipairs(previewTiles)do holder:Hide()end
  for _,holder in ipairs(t.samples)do holder:Hide()end
  G.UpdateArrangementBounds()
 else
  arrange.mover.liveScale,t.liveScale=nil,nil
  position(arrange.mover,l.x,l.y);arrange.mover:SetScale(l.scale/100)
  local cfg=setmetatable({party=draft.party,raid=draft.raid},{__index=L.Settings()})
  local now=GetTime()
  local role,hots=G.ResolveRolePreset(cfg),draft.preview and previewHots(cfg,now)
  renderSamples(arrange.mover,l,raid,cfg,role,hots,now);arrange.mover:Show()
  if draft.preview and role==3 and cfg.personalThreatWarning~=false and not l.showSelf then
   G.Show(arrange.threatDemo,true)
   G.PaintThreatBar(arrange.threatDemo.bar,86)
   arrange.threatTargets[arrange.threatDemo.bar]=true
  end
  if raid and l.tanks then renderTankSamples(t,l,cfg,role,hots,now);t:Show()else t:Hide()end
 end
 arrange:SetScript('OnUpdate',(next(arrange.hotTargets) or next(arrange.threatTargets)) and tickPreview or nil)
 local panel=arrange.options
 panel.title:SetText(raid and 'Raid layout'or 'Party layout')
 panel:SetHeight((raid and 394 or 295)+arrangementStatusHeight)
 if panel:IsShown()then updateLayoutStatus(panel)end
 panel.fields.height.label:SetText(raid and 'Tile height' or 'Health tile height')
 for key,control in pairs(panel.fields)do
  local value=l[key]
  local shown=value~=nil and (key~='keepTanks' or l.tanks)
  G.Show(control,shown)
  if control.label then G.Show(control.label,shown)end
  if key=='nameVisibility'then control:SetText(L.NameVisibilityLabels[value])
  elseif type(value)=='boolean'then control:SetChecked(value)
  elseif type(value)=='number'then control:SetText(tostring(value))end
 end
 panel.tankDirection:SetText(draft.tanks.horizontal and 'Tanks grow horizontally' or 'Tanks grow vertically')
 G.Show(panel.tankDirection,raid and l.tanks)
end
function G.RefreshEmbeddedPreviews()
 for view,preview in pairs(embeddedPreviews)do
  if view.groupFrameSample:IsVisible()then G.RenderConfigEmbedded(view,preview.scene,nil,preview.context)end
 end
end
function G.RefreshPreviews()
 G.RefreshEmbeddedPreviews()
 if draft and not draft.live then refresh()end
end
local function selectContext(context)
 if not draft or draft.context==context or InCombatLockdown()then return end
 if E.HideChoiceMenu then E.HideChoiceMenu()end
 closeMoverMenu(arrange.mover);closeMoverMenu(arrange.tankMover)
 draft.context=context;refresh()
end
function G.OpenArrange(shared)
 if InCombatLockdown()then return false,'Arrange group frames outside combat.'end
 if draft and draft.shared==shared then refresh();return true end
 if draft then hideArrangement()end
 local cfg=L.Settings()
 local setup=shared and E.Setup
 draft={shared=shared,party=shared and cfg.party or C.Copy(cfg.party),raid=shared and cfg.raid or C.Copy(cfg.raid),
  tanks=shared and cfg.tanks or C.Copy(cfg.tanks),
  context=setup and setup.groupArrangeContext or(G.Context()=='raid'and'raid'or'party'),
  preview=not setup or setup.groupPreview~=false,previewStart=GetTime()}
 if not arrange then
  local f=window('StormUIGroupArrange',600,65,true);arrange=f;f:SetPoint('TOP',UIParent,'TOP',0,-12)
  f.hotTargets={};f.threatTargets={};f.hotElapsed=0
  f.party=action(f,'Party',82,13,-11,function()selectContext('party')end)
  f.raid=action(f,'Raid',82,101,-11,function()selectContext('raid')end)
  f.preview=action(f,'Preview',94,189,-11,function()if not draft.live then draft.preview=not draft.preview;refresh()end end)
  f.self=action(f,'Show self',94,289,-11,function()local l=draft[draft.context];l.showSelf=not l.showSelf;refresh()end)
  f.lock=action(f,'Lock layout',101,389,-11,function()finish(true)end)
  f.cancel=action(f,'Cancel',83,496,-11,function()finish(false)end)
  f.hint=widgets().text(f,'Drag to move. Scroll to scale. Right-click for quick layout controls.',13,-41,10,574)
  f.threatDemo=CreateFrame('Frame',nil,f)
  f.threatDemo:SetSize(127,31);f.threatDemo:SetPoint('TOPRIGHT',f,'BOTTOMRIGHT',0,-3)
  f.threatDemo:SetBackdrop({bgFile=[[Interface\DialogFrame\UI-DialogBox-Background]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],edgeSize=9})
  widgets().text(f.threatDemo,'Player frame',9,-6,10,109)
  f.threatDemo.bar=G.CreateThreatBar(f.threatDemo,f.threatDemo,4)
  f.threatDemo:Hide()
  f.mover=mover('Party group',function()return draft[draft.context]end)
  f.tankMover=mover('Assigned tanks',function()return draft.tanks end,true)
  f.tankMover.samples={}
  f.options=makeOptions()
  f:RegisterEvent('PLAYER_REGEN_DISABLED')
  f:SetScript('OnEvent',function()finish(false)end)
 end
 if not shared and E.configWindow then
  local setup=E.Setup
  local closing=setup and setup.closing
  if setup then setup.closing=true end
  E.configWindow:Hide()
  if setup then setup.closing=closing end
 end
 closeEditor()
 arrange:SetSize(shared and 397 or 600,shared and 43 or 65)
 G.Show(arrange.lock,not shared);G.Show(arrange.cancel,not shared);G.Show(arrange.hint,not shared)
 arrange:ClearAllPoints();arrange:SetPoint('TOP',UIParent,'TOP',0,-12);arrange:SetScale(1);arrange.options:SetScale(1)
 refresh();arrange:Show();return true
end
function G.AnchorArrangement(toolbar)
 if not draft or not draft.shared then return end
 arrange:ClearAllPoints();arrange:SetPoint('TOP',toolbar,'BOTTOM',0,-6)
 local scale=toolbar:GetScale();arrange:SetScale(scale);arrange.options:SetScale(scale)
end
function G.CloseArrangement()
 if not draft or not draft.shared then return end
 E.Setup.groupArrangeContext,E.Setup.groupPreview=draft.context,draft.preview
 hideArrangement()
end
local filterRows={'hot','defensive','prep','utility','debuff'}
local filterLabels={hot='HoT',defensive='Defensive',prep='Preparation',utility='Short buff',debuff='Important debuff'}
local function choices(b,values,selected,choose)
 E.ResourceChoiceMenu(b,values,selected,choose)
end
local function rules()
 local db=L.Settings()
 db.rules=db.rules or {}
 return db.rules
end
local function listRules()
 local provider=S.Active();local class=select(2,UnitClass('player'))
 local list={}
 for key,rule in pairs(S.EachFamily(provider))do
  if not rule.class or rule.class==class then list[#list+1]={value=key,label=G.RuleTitle(key,rule)}end
 end
 for key,rule in pairs(rules())do
  if rule.provider==provider then list[#list+1]={value=key,label=G.RuleTitle(key,rule)}end
 end
 table.sort(list,function(a,b)return a.label<b.label end)
 return list
end
local function currentRule()
 local key=tracking.selected
 if not key then return end
 return rules()[key]or {},S.Family(key),key
end
local function refreshRules()
 local f=tracking
 local rule,family,key=currentRule()
 local kind=rule and (rule.kind or family and family.kind or 'utility')
 f.pick:SetText(key and G.RuleTitle(key,rule)or 'Choose a tracked spell')
 f.caster:SetText(rule and ((rule.caster or (kind=='hot'and'mine'or'any'))=='mine' and 'Mine only'or'Any caster')or 'Any caster')
 f.kind:SetText(filterLabels[kind]or 'Short buff')
 f.style:SetText(rule and rule.style=='icon' and 'Icon'or 'Preset style')
 f.enabled:SetChecked(rule and rule.enabled~=false)
 f.remove:SetText(family and 'Reset rule' or 'Remove rule')
 f.priority:SetText(rule and tostring(rule.priority or family and family.priority or 50)or '')
 f.provider:SetText('Spell data: '..S.Active())
 for _,b in ipairs({f.caster,f.kind,f.style,f.remove,f.enabled})do if key then b:Enable()else b:Disable()end end
end
local function updateRule(key,value)
 local _,_,id=currentRule()
 if not id then return end
 local list=rules();list[id]=list[id]or {};list[id][key]=value
 L.ApplySettings();refreshRules()
end
function G.OpenTracking()
 if not tracking then
  local W=widgets()
  local f=window('StormUIGroupTracking',420,268);tracking=f;f:SetPoint('CENTER')
  W.heading(f,'Group frame tracking',nil,14,-14)
  f.pick=W.dropdown(f,'Choose a tracked spell',260,function(b)
   choices(b,listRules(),f.selected,function(key)f.selected=key;refreshRules()end)
  end);f.pick:SetPoint('TOPLEFT',14,-40)
  action(f,'Find spell',106,294,-40,function(b)
   E.ShowSpellSearch(b,function(id)
    id=tonumber(id)
    if not id or not GetSpellInfo(id)then return end
    local provider=S.Active();local key=provider..':'..id
    rules()[key]=rules()[key]or{id=id,provider=provider,kind='utility'}
    f.selected=key;L.ApplySettings();refreshRules()
   end)
  end)
  f.enabled=W.checkbox(f,'Track this spell',-82,true,function(v)updateRule('enabled',v)end)
  f.caster=W.dropdown(f,'Any caster',128,function(b)
   choices(b,{{value='any',label='Any caster'},{value='mine',label='Mine only'}},nil,function(v)updateRule('caster',v)end)
  end);f.caster:SetPoint('TOPLEFT',14,-115)
  f.kind=W.dropdown(f,'Short buff',125,function(b)
   local options={};for _,key in ipairs(filterRows)do options[#options+1]={value=key,label=filterLabels[key]}end
   choices(b,options,nil,function(v)updateRule('kind',v)end)
  end);f.kind:SetPoint('TOPLEFT',147,-115)
  f.style=W.dropdown(f,'Preset style',122,function(b)
   choices(b,{{value='auto',label='Preset style'},{value='icon',label='Icon'}},nil,function(v)updateRule('style',v)end)
  end);f.style:SetPoint('TOPLEFT',278,-115)
  f.remove=action(f,'Remove rule',114,14,-159,function()
   local _,_,key=currentRule()
   if key then rules()[key]=nil;f.selected=nil;L.ApplySettings();refreshRules()end
  end)
  W.text(f,'Priority',174,-163,10,102)
  f.priority=W.editBox(f,60,24);f.priority:SetPoint('TOPLEFT',278,-159);f.priority:SetNumeric(true)
  f.priority:SetScript('OnEnterPressed',function(self)
   local value=tonumber(self:GetText())
   if value then updateRule('priority',math.max(1,math.min(100,value)))end
   self:ClearFocus()
  end)
  f.provider=W.dropdown(f,'Spell data',190,function(b)
   choices(b,{{value='Auto',label='Detect server'},{value='Standard',label='Standard 3.3.5'},{value='Epoch',label='Project Epoch'}},nil,function(v)
    L.SetProvider(v);f.selected=nil;refreshRules()
   end)
  end);f.provider:SetPoint('TOPLEFT',14,-204)
  action(f,'Close',83,317,-204,function()f:Hide()end)
  f:SetScript('OnHide',editorHidden)
  UISpecialFrames=UISpecialFrames or {};UISpecialFrames[#UISpecialFrames+1]=f:GetName()
 end
 refreshRules();showEditor(tracking);return true
end
local bindingsWindow
local function refreshBindings()
 local list=L.Settings().bindings or {};local provider=S.Active()
 for key,control in pairs(bindingsWindow.buttons)do
  local rule=list[key]
  control:SetText(rule and rule.provider==provider and GetSpellInfo(rule.id)or 'Choose spell')
 end
end
function G.OpenBindings()
 if InCombatLockdown()then return false,'Change group click bindings outside combat.'end
 if not bindingsWindow then
  local f=window('StormUIGroupBindings',386,294);bindingsWindow=f;f:SetPoint('CENTER')
  widgets().heading(f,'Group frame click bindings',nil,14,-14)
  widgets().text(f,'Left-click targets. Right-click opens the unit menu.',14,-40,10,350)
  f.buttons={}
  for i,mod in ipairs({'shift','ctrl','alt'})do for button=1,2 do
   local key=mod..button;local y=-63-30*((i-1)*2+button-1)
   widgets().text(f,mod:upper()..(button==1 and ' + Left'or' + Right'),14,y-5,10,115)
   f.buttons[key]=action(f,'Choose spell',168,133,y,function(b)
    E.ShowSpellSearch(b,function(id)
     id=tonumber(id)
     if not id or not S.Known({id},S.Spellbook())then E.Print('Choose a learned spell.');return end
     local cfg=L.Settings();cfg.bindings=cfg.bindings or {};cfg.bindings[key]={provider=S.Active(),id=id}
     L.ApplySettings();refreshBindings()
    end)
   end)
   action(f,'Clear',58,307,y,function()
    local cfg=L.Settings();if cfg.bindings then cfg.bindings[key]=nil end
    L.ApplySettings();refreshBindings()
   end)
  end end
  action(f,'Close',78,287,-250,function()f:Hide()end)
  f:SetScript('OnHide',editorHidden)
  UISpecialFrames=UISpecialFrames or {};UISpecialFrames[#UISpecialFrames+1]=f:GetName()
  f:RegisterEvent('PLAYER_REGEN_DISABLED');f:SetScript('OnEvent',function()f:Hide()end)
 end
 refreshBindings();showEditor(bindingsWindow);return true
end
end
