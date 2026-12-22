local E=EpochModsStormscion
local B=E.StormBar
local driver=CreateFrame('Frame')
local active,overlays,changes={},{},{}
local editing,dirty,layout,ready,running,combat
local nextSample,nextReveal=0,0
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
 wipe(active)
 for _,p in ipairs(B.panels)do
  if p.bar and p.visible then
   if p.showDurability~=nil then active.durability=true end
   for i=1,p.used do
    local e=p.pool[i].e
    if e.mode then active[e.w.id]=true end
   end
  end
 end
 B.Sample(active,GetTime());dirty=true
end
local function syncReplacements()
 local zone,bags,menu=false,false,false
 for _,p in ipairs(B.panels)do
  if p.bar and p.visible then
   for i=1,p.used do
    local e=p.pool[i].e
    if e.mode then
     local id=e.w.id
     if id=='zone'and e.mode~='label'and not e.collapsed and e.text~=''then zone=true end
     if not p.bar.hover then
      if id=='bags'and B.widgets.bags.available()then bags=true end
      if id=='menu'and B.widgets.menu.available()then menu=true end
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
 for _,p in ipairs(B.panels)do
  local b=p.bar
  if b then
   local alpha=1
   if combat and b.combat~=false then alpha=b.combat=='dim' and .2 or 0 end
   if not editing and not B.customizing and b.hover and not overlays[b.edge].shown then alpha=0 end
   if transition(p,alpha,instant,combatChange)then changed=true end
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
local function tick(self,elapsed)
 if layout and not InCombatLockdown()then B.Refresh();return end
 local now=GetTime()
 B.InteractTick(now)
 if next(fading)then for p in pairs(fading)do paintFade(p,now)end end
 if not editing and next(overlays)and now>=nextReveal then nextReveal=now+.04;reveal(now)end
 if now>=nextSample and (active.coords or active.performance or active.clock or active.dungeonfinder)then
  nextSample=now+(active.coords and .25 or 1)
  B.Sample(active,now)
 end
 if dirty or next(changes)then
  local redraw=false
  for _,p in ipairs(B.panels)do
   if p.bar and p.visible and B.UpdateValues(p,not dirty and changes or nil)then redraw=true end
  end
  local check=dirty or redraw or changes.zone
  dirty=nil;wipe(changes)
  -- Overflow can change the visible widget set after a value grows.
  if redraw then visibleIDs()end
  if check then syncReplacements()end
 end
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
function B.Customize()B.OpenSettings()end
local events={'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED',
 'DISPLAY_SIZE_CHANGED','UI_SCALE_CHANGED','ZONE_CHANGED','ZONE_CHANGED_NEW_AREA','ZONE_CHANGED_INDOORS',
 'BAG_UPDATE','PLAYER_MONEY','UPDATE_INVENTORY_DURABILITY','PLAYER_EQUIPMENT_CHANGED','PLAYER_XP_UPDATE',
 'PLAYER_LEVEL_UP','UPDATE_FACTION','FRIENDLIST_UPDATE','GUILD_ROSTER_UPDATE','UPDATE_PENDING_MAIL','MAIL_INBOX_UPDATE',
 'QUEST_LOG_UPDATE','UPDATE_EXHAUSTION','PLAYER_GUILD_UPDATE','PLAYER_UPDATE_RESTING'}
local interests={BAG_UPDATE='bags',PLAYER_MONEY='gold',UPDATE_INVENTORY_DURABILITY='durability',
 PLAYER_EQUIPMENT_CHANGED='gear',PLAYER_XP_UPDATE='xp',PLAYER_LEVEL_UP='xp',UPDATE_FACTION='reputation',
 FRIENDLIST_UPDATE='friends',GUILD_ROSTER_UPDATE='guild',PLAYER_GUILD_UPDATE='guild',UPDATE_PENDING_MAIL='mail',MAIL_INBOX_UPDATE='mail',
 QUEST_LOG_UPDATE='quests',UPDATE_EXHAUSTION='xp',PLAYER_UPDATE_RESTING='xp'}
for _,event in ipairs(events)do driver:RegisterEvent(event)end
driver:SetScript('OnEvent',function(_,event)
 if interests[event]=='mail' then B.MailChanged(active.mail and event or nil)end
 if event=='PLAYER_LOGIN'or event=='PLAYER_ENTERING_WORLD'then ready=true;B.Refresh()
 elseif event=='PLAYER_REGEN_ENABLED'then
  combat=false
  if layout then B.Refresh()elseif running then visibility(false,true)end
 elseif running then
  if event=='PLAYER_REGEN_DISABLED'then
   combat=true;B.EndDrag(true);B.ClosePopups();B.CloseEditor();visibility(false,true)
  elseif event=='UI_SCALE_CHANGED'or event=='DISPLAY_SIZE_CHANGED'then layout=true
  elseif interests[event]then
   local id=interests[event]
   if active[id]then changes[id]=true end
   if event=='PLAYER_EQUIPMENT_CHANGED'then changes.durability=true end
  else dirty=true end
 end
end)
E.CPA.RegisterModule('stormbar',B,{title='StormBar',description='Right-click a widget to change its display. Right-click empty space to add shortcuts. Drag in Arrange frames.',
 actions={{method='Unlock',label='Arrange frames'}},sections={
 {id='stormbar_tools',title='Bars and widgets',fields={
  {type='action',method='Customize',label='Customize StormBar',tooltip='Set edges, size, themes, widgets and visibility. You can also use /sui bar.'},
  {key='replaceZone',type='toggle',default=true,label='Replace minimap zone title',tooltip='Only when a horizontal Zone widget shows the location.'},
  {key='hideBags',type='toggle',default=false,label='Hide native backpack button',tooltip='Keep access through a bag hotkey or a visible StormBar Bags widget.'},
  {key='hideMenu',type='toggle',default=false,label='Replace game menu shortcut',tooltip='Requires a visible Menu widget.'},
 }},
}})
