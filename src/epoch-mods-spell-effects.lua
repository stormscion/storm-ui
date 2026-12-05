-- The spell editor uses each feature's existing rules and ordering.
do
local E=EpochModsStormscion
local T=E.PlayerAuras and E.PlayerAuras.Trackers
local U,W=E.ResourceConfigUI,E.ConfigWidgets
if not (T and T.List and U and W)then return end
local M={};E.SpellEffects=M
local trackerGroups={{'procs','Proc icon',1},{'missing','Missing buff reminder',1},
 {'priorityDebuffs','Missing target debuff',2},{'cooldowns','Cooldown icon'}}
local modes={{},{}};local sides={'left','right'}
local auraTypes={'Buff','Debuff'}
local white={1,1,1}
local function book()
 local entries,byID,byName,lanes={},{},{},{}
 local function entry(id)
  id=tonumber(id)
  if not id or id<=0 then return end
  if byID[id]then return byID[id]end
  local name,_,icon=GetSpellInfo(id)
  local row=name and byName[name]
  if not row then
   row={id=id,name=name or ('Spell '..id),icon=icon,tracker={},tints={},timers={{},{}}}
   entries[#entries+1]=row
   if name then byName[name]=row end
  end
  byID[id]=row
  return row
 end
 for _,definition in ipairs(trackerGroups)do
  local group,kind=definition[1],definition[3]
  for i,item in ipairs(T.List.GetItems(group))do
   local row=entry(item.id)
   if row then row.tracker[group]={index=i,item=item};row.used=true;if kind then row[kind]=true end end
  end
 end
 local S=E.ConditionalColors
 if S then
  local cfg=S.Settings()
  for _,key in ipairs(cfg.order)do
   local rule=cfg.rules[key]
   local row=rule and entry(rule.spell)
   if row then
    local kind=rule.filter==2 and 2 or 1
    row[kind]=true;row.used=true
    row.tints[#row.tints+1]={key=key,rule=rule,kind=kind}
   end
  end
 end
 local L=E.Resources and E.Resources.TimerLanes
 if L and L.GetLayout then
  local layout=L.GetLayout(true)
  for _,side in ipairs(sides)do
   for _,bar in ipairs(layout[side].items)do if bar.kind=='lane'then
    local key=bar.key
    local items=L.GetItems(key)
    if items and not L.HasListCast(items)then
     local location=layout.horizontal and (side=='left'and'Top'or'Bottom')or(side=='left'and'Left'or'Right')
     lanes[#lanes+1]={value=key,label=location..' / '..bar.label,enabled=bar.enabled}
     for i,item in ipairs(items)do
      local builtin=item.type=='timer'and L.BuiltinTimers[item.source]
      local row=entry(item.id or (builtin and builtin.id))
      if row then
       local tag=item.tag or (builtin and builtin.tag)
       local kind=tag=='debuff'and 2 or 1
       row[kind]=true;row.used=true;row.timers[kind][key]=i
      end
     end
    end
   end end
  end
 end
 local spec=T.RecommendationSpec()
 local preset=E.TrackerPreset and E.TrackerPreset(spec)
 for _,definition in ipairs(trackerGroups)do
  local group,kind=definition[1],definition[3]
  for _,item in ipairs(preset and preset[group]or{})do
   local row=entry(item.id)
   if row then row.suggested=true;if kind then row[kind]=true end end
  end
 end
 for _,item in ipairs(E.ClassResourceItems and E.ClassResourceItems(spec)or{})do
  local row=entry(item.id)
  if row then row.suggested=true;row[item.tag=='debuff'and 2 or 1]=true end
 end
 for _,row in ipairs(entries)do if not (row[1]or row[2])then row[1]=true end end
 table.sort(entries,function(a,b)
  if a.used~=b.used then return a.used==true end
  if a.name==b.name then return a.id<b.id end
  return a.name<b.name
 end)
 return entries,lanes,entry
end
local function inCombat()
 return InCombatLockdown and InCombatLockdown()
end
local function run(frame,method,...)
 local ok,message
 if inCombat()then ok,message=false,'Edit spell effects outside combat.'
 else ok,message=method(...)end
 frame.message=ok==false and message or nil
 frame.page.refresh()
end
local function trackerIcon(group,use,id,on)
 if not use then if on then return T.List.AddSpell(group,id)end;return end
 if on and use.item.enabled==false then
  local ok,message=T.List.SetAction(group,use.index,'enabled',true)
  if ok==false then return ok,message end
 end
 return T.List.SetAction(group,use.index,'showIcon',on)
end
local function usable(button,wanted)
 if wanted then button:Enable()else button:Disable()end
end
local function tint(frame,on)
 local S=E.ConditionalColors
 local rule=frame.tint and frame.tint.rule
 if rule then rule.enabled=on
 elseif on then
  local ok,key=S.AddRuleForSpell(frame.spell.id,frame.kind,frame.tintChoice or 1)
  if not ok then return ok,key end
  frame.state.tint=key
 end
 S.ApplySettings()
end
local function newTimer(frame)
 local L=E.Resources and E.Resources.TimerLanes
 if not L then return end
 local options={}
 for _,side in ipairs(sides)do
  for _,target in ipairs(L.AddTargets(side))do
   if target.count<target.max then
    options[#options+1]={value={side,target.key},label='New bar with '..target.label..' ('..side..')'}
   end
  end
 end
 if #options==0 then return run(frame,function()return false,'Enable a meter or free a timer bar slot in Resources.'end)end
 E.ResourceChoiceMenu(frame.timerNew,options,nil,function(destination)
  run(frame,function()
   local tag=frame.kind==2 and'debuff'or'buff'
   local ok,key=L.AddLane(destination[1],destination[2],8,{{type='spell',id=frame.spell.id,tag=tag}})
   if ok then frame.state.lane=key;return true end
   return ok,key
  end)
 end)
end
function M.Build(page,kind)
 local frame=CreateFrame('Frame',nil,page);frame:SetSize(340,260);frame.page=page;frame.kind=kind;frame.state=modes[kind]
 frame.controls={};frame.refresh=page.refresh
 local state=frame.state
 local function selectSpell(id)
  state.id=tonumber(id);state.lane=nil;state.tint=nil;frame.tintChoice=nil;frame.message=nil
  page.refresh()
 end
 local function selectRule(key)
  local rule=E.ConditionalColors.Settings().rules[key]
  if not rule then return end
  local filter=rule.filter==2 and 2 or 1
  if filter~=kind then return M.Open(filter,tonumber(rule.spell),nil,nil,key)end
  state.id,state.tint,state.showTint=tonumber(rule.spell),key,true
  page.refresh()
 end
 local function dropdown(parent,width,x,y,callback)
  local b=W.dropdown(parent,'',width,callback)
  b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  return b
 end
 local function button(parent,label,width,x,y,callback)
  local b=W.button(parent,label,width,callback)
  b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  return b
 end
 local function toggle(parent,label,y,callback)
  return W.checkbox(parent,label,y,false,callback)
 end
 frame.select=dropdown(frame,248,4,0,function(anchor)
  local options={}
  for _,row in ipairs(frame.entries)do
   options[#options+1]={value=row.id,label=row.name..(row.used and '' or ' (suggested)'),icon=row.icon}
  end
  E.ResourceChoiceMenu(anchor,options,frame.spell and frame.spell.id,selectSpell)
 end)
 frame.search=button(frame,'Find spell',82,256,0,function(anchor)
  if E.ShowSpellSearch then E.ShowSpellSearch(anchor,selectSpell)end
 end)
 local controls=CreateFrame('Frame',nil,frame);controls:SetSize(340,178)
 controls:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-29)
 frame.trackers={}
 local y=-2
 for _,definition in ipairs(trackerGroups)do
  local group,label,scope=definition[1],definition[2],definition[3]
  if not scope or scope==kind then
   local row={}
   row.check=toggle(controls,label,y,function(on)
    run(frame,trackerIcon,group,frame.spell.tracker[group],frame.spell.id,on)
   end)
   row.status=W.text(controls,'',191,y-4,9,84);row.status:SetTextColor(.7,.71,.74)
   row.options=button(controls,'Options',62,276,y+2,function()
    E.OpenTrackerActions(group,frame.spell.tracker[group].index)
   end)
   frame.trackers[group]=row;y=y-25
  end
 end
 frame.timer=toggle(controls,'Show on timer bar',y,function(on)
  local L=E.Resources.TimerLanes
  local key=state.lane
  local index=frame.spell.timers[kind][key]
  if on and not index then run(frame,L.AddSpell,key,frame.spell.id,kind==2 and'debuff'or nil)
  elseif not on and index then run(frame,L.RemoveItem,key,index)end
 end)
 W.tip(frame.timer,'Add this aura to the selected Resources timer bar.')
 frame.timerBar=dropdown(controls,139,139,y+2,function(anchor)
  E.ResourceChoiceMenu(anchor,frame.lanes,state.lane,function(key)state.lane=key;page.refresh()end)
 end)
 W.tip(frame.timerBar,function()return frame.timerBar:GetText()end)
 frame.timerNew=button(controls,'New',56,282,y+2,function()if not inCombat()then newTimer(frame)end end)
 W.tip(frame.timerNew,'Create a Resources timer bar for this spell.')
 y=y-27
 frame.tintCheck=toggle(controls,'Tint a bar',y,function(on)run(frame,tint,frame,on)end)
 W.tip(frame.tintCheck,'Apply this tint to the Player Frame and Resources when Colors is enabled.')
 frame.tintBar=dropdown(controls,125,139,y+2,function(anchor)
  local S=E.ConditionalColors;local options={}
  for i,label in ipairs(S.TintChoices)do options[i]={value=i,label=label}end
  E.ResourceChoiceMenu(anchor,options,frame.tintChoice,function(choice)
   run(frame,function()
    frame.tintChoice=choice
    if frame.tint then S.SetTintChoice(frame.tint.rule,choice);S.ApplySettings()end
   end)
  end)
 end)
 frame.tintColor=U.ColorSwatch(controls,30,24)
 frame.tintColor:SetPoint('TOPLEFT',controls,'TOPLEFT',268,y+2)
 frame.tintColor:SetScript('OnClick',function()
  local select=frame.tint
  if inCombat()or not select then return end
  local S=E.ConditionalColors
  U.OpenColor('conditionalColors',{key='spellTint',rgbOnly=true},function()page.refresh()end,{
   owner=frame.tintColor,get=function()return select.rule.color or white end,
   set=function(value)
    if not inCombat()and S.Settings().rules[select.key]==select.rule then select.rule.color=value;S.ApplySettings()end
   end,
  })
 end)
 W.tip(frame.tintColor,'Choose the aura tint shared by the Player Frame and Resources.')
 y=y-28
 frame.tintOptions=button(frame,'Tint options',108,230,0,function()
  state.showTint=not state.showTint
  page.refresh()
 end)
 W.tip(frame.tintOptions,'Edit tint strength, add colors for this spell, or choose which rule takes priority.')
 local order=dropdown(frame,216,4,0,function(anchor)
  local options={{value='',label='Hide priority lists'}}
  for _,definition in ipairs(trackerGroups)do
   local scope=definition[3]
   if (not scope or scope==kind)and T.ListFields[definition[1]]then options[#options+1]={value=definition[1],label=definition[2]}end
  end
  E.ResourceChoiceMenu(anchor,options,state.order,function(value)state.order=value~=''and value or nil;page.refresh()end)
 end)
 W.tip(order,'Reorder or remove tracker entries, set icon colors, and apply specialization presets.')
 local hint=W.text(frame,'',5,0,9,330);hint:SetHeight(26);hint:SetTextColor(.82,.72,.51)
 local queues={}
 local function makeTintPanel(use)
  local S=E.ConditionalColors
  local panel=CreateFrame('Frame',nil,frame);panel:SetSize(340,116);panel.controls={}
  panel.rules=dropdown(panel,334,4,0,function(anchor)
   local cfg=S.Settings()
   local options={}
   for index,key in ipairs(cfg.order)do
    local rule=cfg.rules[key]
    if rule then
     local spell=tonumber(rule.spell)
     local name,_,icon
     if spell then name,_,icon=GetSpellInfo(spell)end
     local bar=S.TintChoices[S.TintChoice(rule)]
     local label=index..'. '..(name or rule.spell~=''and rule.spell or'Unassigned')..' / '..bar..' ('..auraTypes[rule.filter==2 and 2 or 1]..')'
     options[#options+1]={value=key,label=label,icon=icon}
    end
   end
   E.ResourceChoiceMenu(anchor,options,frame.tint and frame.tint.key,selectRule)
  end)
  W.tip(panel.rules,'The first active rule for a bar wins. This list includes both buff and debuff tints.')
  panel.strength=U.Field(panel,'conditionalColors',{
   key='rules.'..use.key..'.strength',label='Tint strength (%)',type='range',min=0,max=100,step=1,default=100,
  })
  panel.strength:SetPoint('TOPLEFT',panel,'TOPLEFT',0,-27)
  panel.earlier=button(panel,'Earlier',75,4,-61,function()run(frame,S.MoveRule,frame.tint.key,-1)end)
  panel.later=button(panel,'Later',75,85,-61,function()run(frame,S.MoveRule,frame.tint.key,1)end)
  panel.add=button(panel,'Add tint',82,166,-61,function()
   run(frame,function()
    local ok,key=S.AddRuleForSpell(frame.spell.id,kind,frame.tintChoice or 1)
    if ok then state.tint=key;S.ApplySettings()end
    return ok,key
   end)
  end)
  panel.remove=button(panel,'Remove',84,254,-61,function()run(frame,S.RemoveRule,frame.tint.key)end)
  panel.spell=button(panel,'Change spell',108,4,-90,function(anchor)
   local picked=frame.tint
   E.ShowSpellSearch(anchor,function(id)
    run(frame,function()
     if S.Settings().rules[picked.key]~=picked.rule then return end
     picked.rule.spell=tostring(id)
     state.id=id
     S.ApplySettings()
    end)
   end)
  end)
  panel.filter=dropdown(panel,98,118,-90,function(anchor)
   local picked=frame.tint
   E.ResourceChoiceMenu(anchor,{{value=1,label='Buff'},{value=2,label='Debuff'}},kind,function(filter)
    if filter==kind then return end
    run(frame,function()
     if S.Settings().rules[picked.key]~=picked.rule then return end
     picked.rule.filter=filter
     S.ApplySettings()
     selectRule(picked.key)
    end)
   end)
  end)
  panel.preview=CreateFrame('Frame',nil,panel);panel.preview:SetSize(340,78)
  panel.preview:SetPoint('TOPLEFT',panel,'TOPLEFT',0,-118)
  return panel
 end
 local function refreshTintPanel()
  local S=E.ConditionalColors
  local cfg=S.Settings()
  local use=frame.tint
  local key=use and use.key or cfg.order[1]
  if not key then return 0 end
  local panel=frame.tintPanel or makeTintPanel({key=key});frame.tintPanel=panel
  local rule=use and use.rule
  local index=0
  for position,id in ipairs(cfg.order)do if key==id then index=position;break end end
  panel.rules:SetText(use and ('Tint priority '..index..' / '..#cfg.order)or 'Choose a tint rule')
  panel.strength.field.key='rules.'..key..'.strength'
  if rule then panel.strength:Show();panel.strength.refresh()else panel.strength:Hide()end
  usable(panel.earlier,rule and index>1);usable(panel.later,rule and index<#cfg.order)
  usable(panel.remove,rule);usable(panel.add,frame.spell and #cfg.order<S.maxRules)
  usable(panel.spell,rule and E.ShowSpellSearch);usable(panel.filter,rule)
  panel.filter:SetText(auraTypes[kind])
  local ui=E.PlayerFrame and E.PlayerFrame.PreviewUI
  local sample=rule and (rule.bar==1 or rule.bar==2) and ui and ui.RenderColors
  if sample then
   local weight=rule.enabled~=false and cfg.enabled~=false and S.Strength(rule,100)or 0
   sample(panel.preview,rule.bar,S.PowerType(rule.power),rule.color or white,weight)
   panel.preview:Show()
  else panel.preview:Hide()end
  return sample and 198 or 116
 end
 function frame.Refresh()
  local self=frame
  local entries,lanes,entry=book()
  local spell=state.id and entry(state.id)
  local list={}
  for _,row in ipairs(entries)do
   if row[kind] or row==spell then
    list[#list+1]=row
    if not state.id and state.lane and row.timers[kind][state.lane] and not spell then spell=row end
   end
  end
  local S=E.ConditionalColors
  local colors=S and S.Settings()
  local savedRule=state.tint and colors and colors.rules[state.tint]
  local unassigned=savedRule and not tonumber(savedRule.spell)
  if unassigned then spell=nil else spell=spell or list[1]end
  state.id=spell and spell.id
  local stateLane
  self.entries,self.spell,self.lanes=list,spell,lanes
  self.select:SetText(spell and spell.name or 'Choose a spell')
  usable(self.select,#list>0)
  self.tint=nil
  local bottom=spell and 29-y or 29
  if spell then
   controls:Show()
   local cfg=T.Settings()
   for group,row in pairs(self.trackers)do
    local use=spell.tracker[group]
    local set=use and use.item.enabled~=false and use.item.showIcon~=false
    local groupActive=T.GroupEnabled(cfg,group)
    local combined=group=='cooldowns' and T.CooldownPlacement(cfg)==2
    row.check:SetChecked(not not (set and not combined))
    row.status:SetText(combined and 'Uses proc list' or set and not groupActive and 'Tracker off' or '')
    usable(row.check,not combined)
    usable(row.options,use and not combined and E.OpenTrackerActions)
   end
   local firstUsed
   for _,lane in ipairs(lanes)do
    if lane.value==state.lane then stateLane=lane end
    if spell.timers[kind][lane.value]and not firstUsed then firstUsed=lane end
   end
   stateLane=stateLane or firstUsed or lanes[1]
   state.lane=stateLane and stateLane.value
   self.timer:SetChecked(stateLane and spell.timers[kind][state.lane]~=nil);usable(self.timer,stateLane)
   self.timerBar:SetText(stateLane and(stateLane.label..(stateLane.enabled and ''or' (off)'))or 'Choose a bar')
   usable(self.timerBar,#lanes>0);usable(self.timerNew,E.Resources and E.Resources.TimerLanes)
   for _,use in ipairs(spell.tints)do
    if use.kind==kind and (not self.tint or use.key==state.tint)then self.tint=use end
   end
   local rule=self.tint and self.tint.rule
   if rule then self.tintChoice=S.TintChoice(rule)end
   self.tintCheck:SetChecked(rule and rule.enabled~=false);usable(self.tintCheck,S)
   self.tintBar:SetText(S and S.TintChoices[self.tintChoice or 1]or 'Choose a bar');usable(self.tintBar,S)
   usable(self.tintColor,rule)
   self.tintColor.swatch:SetVertexColor(E.CPA.Color(rule and rule.color,white))
  else
   controls:Hide()
   if unassigned then self.tint={key=state.tint,rule=savedRule}end
  end
  hint:ClearAllPoints();hint:SetPoint('TOPLEFT',self,'TOPLEFT',5,-bottom)
  hint:SetText(self.message or'')
  if self.message then bottom=bottom+27 end
  order:ClearAllPoints();order:SetPoint('TOPLEFT',self,'TOPLEFT',4,-bottom)
  order:SetText(state.order and ('Priority / '..T.GroupLabel(state.order))or 'Tracker priorities')
  self.tintOptions:ClearAllPoints();self.tintOptions:SetPoint('TOPLEFT',self,'TOPLEFT',230,-bottom)
  local hasTints=colors and #colors.order>0
  self.tintOptions:SetText(state.showTint and hasTints and 'Hide tints'or'Tint options')
  usable(self.tintOptions,hasTints)
  bottom=bottom+30
  local tintHeight=state.showTint and S and refreshTintPanel()or 0
  if self.tintPanel then
   if tintHeight>0 then
    self.tintPanel:ClearAllPoints();self.tintPanel:SetPoint('TOPLEFT',self,'TOPLEFT',0,-bottom)
    self.tintPanel:SetHeight(tintHeight);self.tintPanel:Show();bottom=bottom+tintHeight+5
   else self.tintPanel:Hide()end
  end
  for key,queue in pairs(queues)do if key~=state.order then queue:Hide()end end
  local field=state.order and T.ListFields[state.order]
  if field then
   local queue=queues[state.order]
   if not queue then
    queue=E.BuildResourceSpellPicker(self,field);queues[state.order]=queue
   end
   queue:ClearAllPoints();queue:SetPoint('TOPLEFT',self,'TOPLEFT',0,-bottom)
   queue.refresh();queue:Show();bottom=bottom+queue:GetHeight()
  end
  self:SetHeight(bottom+4)
 end
 return frame
end
function M.Open(kind,id,lane,group,tint)
 kind=kind==2 and 2 or 1
 local state=modes[kind]
 state.id,state.lane,state.tint,state.order,state.showTint=id,lane,tint,group,tint~=nil
 E.OpenConfig()
 return E.SelectConfigSection('auraTrackers','tracker_spells_'..kind)
end
end
