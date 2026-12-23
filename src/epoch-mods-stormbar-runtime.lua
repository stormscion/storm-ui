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
