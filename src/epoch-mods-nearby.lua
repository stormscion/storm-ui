do
local E=EpochModsStormscion
local C=E.CPA
local N={}
E.Nearby=N
local driver=CreateFrame('Frame')
local cfg,watch,ignore,stealth
local recent,rows={},{}
local questSpawns,questNames={},{}
local sightingLifetime,questCooldown=30,300
local nextQuestCleanup=0
local objectives,ids,names=nil,{},{}
local dirty,nextScan,nextNotice=true,0,0
local preview=false
local pvp,combatActive,menu
local function playerFlagged()return UnitIsPVP('player')or (UnitIsPVPFreeForAll and UnitIsPVPFreeForAll('player'))end
local function syncCombat()
 local wanted=N.active and (pvp and (cfg.players~=false or cfg.stealth~=false)or next(watch)or next(names))and true or false
 if wanted==combatActive then return end
 combatActive=wanted
 if wanted then driver:RegisterEvent('COMBAT_LOG_EVENT_UNFILTERED')
 else driver:UnregisterEvent('COMBAT_LOG_EVENT_UNFILTERED')end
end
local labels={player='Hostile player',stealth='Stealth detected',rare='Rare creature',quest='Quest target',watch='Watch list'}
local icons={player='Ability_DualWield',stealth='Ability_Stealth',rare='Ability_Hunter_EagleEye',quest='INV_Misc_Book_09',watch='Ability_Hunter_SniperShot'}
local sample={{name='Nightwind',kind='stealth',class='ROGUE'},{name='Broken Tooth',kind='rare',level=37},{name='Mor’Ladim',kind='quest',level=35}}
for _,entry in ipairs(sample)do entry.icon,entry.label=icons[entry.kind],labels[entry.kind]end
N.SampleRows=sample
local function parse(text)
 local out={}
 for name in (text or ''):gmatch('[^,;]+')do
  name=name:match('^%s*(.-)%s*$')
  if name~=''then out[name:lower()]=true end
 end
 for key in pairs(cfg.nearbyPaused or {})do out[key]=nil end
 return out
end
local function toggle(key,name)
 local result,found={},false
 for part in (cfg[key]or ''):gmatch('[^,;]+')do
  part=part:match('^%s*(.-)%s*$')
  if part:lower()==name:lower()then found=true else result[#result+1]=part end
 end
 if not found then result[#result+1]=name end
 if cfg.nearbyPaused then cfg.nearbyPaused[name:lower()]=nil end
 cfg[key]=table.concat(result,', ')
 watch,ignore=parse(cfg.watch),parse(cfg.ignore)
 syncCombat()
 if menu and menu:IsShown()then menu.refresh()end
end

-- The quest model replaces its index on rebuild. Never load a data pack for detection.
local function refreshGoals()
 local units=E.QuestModel and E.QuestModel.units
 if units==objectives and not dirty then return end
 objectives,dirty=units,nil
 wipe(ids);wipe(names)
 if cfg.quests==false then syncCombat();return end
 local watched
 if GetNumQuestWatches and GetQuestIndexForWatch then
  watched={}
  for i=1,GetNumQuestWatches()do
   local index=GetQuestIndexForWatch(i)
   local id=index and select(9,GetQuestLogTitle(index))
   if id then watched[id]=true end
  end
  if not next(watched)then syncCombat();return end
 end
 if units and next(units)then
  for id,list in pairs(units)do
   for _,d in ipairs(list)do
    local r,line=d.ref,d.line
    if (watched and watched[d.quest.id]or not watched and d.quest.watched)and d.style=='objective'and r.role=='A'and not d.quest.failed and not d.quest.done
     and not d.dialogue and not d.observation and not (line and line.done)and (line and line.count or r.count)==1 then
     local name
     if r.kind=='U'then name=r.name
     elseif r.kind=='I'and tonumber(r.units)==id and E.QuestData then
      for _,source in ipairs(E.QuestData.Sources(r)or {})do
       if source.kind=='U'and source.id==id then name=source.name;break end
      end
     end
     if name and name~=''then ids[id]=true;names[name]=true end
    end
   end
  end
 elseif GetNumQuestLogEntries then
  for i=1,GetNumQuestLogEntries()do
   local _,_,_,_,header,_,done=GetQuestLogTitle(i)
   if not header and (not done or done==0)and IsQuestWatched and IsQuestWatched(i)then
    for j=1,GetNumQuestLeaderBoards(i)or 0 do
     local text,kind,finished=GetQuestLogLeaderBoard(j,i)
     local name=kind=='monster'and not finished and text and text:match('^(.+):%s*0%s*/%s*1%s*$')
     if name then names[name:gsub(' slain$',''):gsub(' killed$','')]=true end
    end
   end
  end
 end
 syncCombat()
end
local function tooltip(row)
 local v=row.entry
 if not v then return end
 GameTooltip:SetOwner(row,'ANCHOR_RIGHT')
 GameTooltip:SetText(v.name)
 GameTooltip:AddLine(labels[v.kind],1,.82,.35)
 if v.time then
  GameTooltip:AddLine(('Last seen %ds ago'):format(math.floor(GetTime()-v.time)),1,1,1)
  GameTooltip:AddLine('Right-click to ignore. Shift-right-click to '..(watch[v.key]and 'stop watching.'or 'watch.'),.7,.85,1)
 end
 GameTooltip:Show()
end
local paint
local width,step,iconSize=244,30,21
local function animate(row,dt)
 local entry=row.entry
 local now=GetTime()
 local elapsed=E.ReducedMotion and E.ReducedMotion()and 1 or now-entry.alert
 local stale=now-entry.time
 local intro=math.min(1,elapsed/.20)
 local alpha=math.min(intro,math.max(0,(30-stale)/5))
 local pulse=elapsed<.85 and math.sin(elapsed*math.pi/.85)^2 or 0
 row:SetAlpha(alpha)
 row.flash:SetAlpha(.34*pulse)
 local offset=math.floor(12*(1-intro)^2+.5)
 if offset~=row.offset then
  row:SetPoint('TOPLEFT',N.frame,'TOPLEFT',offset,row.y);row.offset=offset
 end
 if elapsed>=.85 and (stale<25 or stale>=30)then row:SetScript('OnUpdate',nil)end
end
local function createList()
 local frame=CreateFrame('Frame',nil,UIParent)
 N.frame=frame
 frame:SetSize(width,step*6);frame:SetClampedToScreen(true);frame:EnableMouse(false)
 local feed={root=frame,width=width,step=step,iconSize=iconSize,fontSize=13,rows=rows}
 for i=1,6 do
  local row=E.TextDisplays.CreateFeedRow(feed,i,'Button')
  row.y=-(i-1)*step
  row.name:ClearAllPoints();row.name:SetPoint('LEFT',row,'LEFT',iconSize+10,0);row.name:SetWidth(width-iconSize-55)
  row.amount:SetWidth(38)
  row.flash=row:CreateTexture(nil,'BORDER');row.flash:SetAllPoints(row.back)
  row.flash:SetTexture([[Interface\Buttons\WHITE8X8]]);row.flash:SetAlpha(0)
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
  row:RegisterForClicks('RightButtonUp')
  row:SetScript('OnEnter',tooltip)
  row:SetScript('OnLeave',function()GameTooltip:Hide()end)
  row:SetScript('OnClick',function(self)
   if preview or not self.entry then return end
   local entry=self.entry
   if IsShiftKeyDown()then toggle('watch',entry.name)
   else toggle('ignore',entry.name);recent[entry.key]=nil end
   GameTooltip:Hide();paint()
  end)
 end
end
local visible={}
paint=function()
 wipe(visible)
 if preview then
  for i,v in ipairs(sample)do visible[i]=v end
 elseif N.active and cfg.showList then
  for _,v in pairs(recent)do visible[#visible+1]=v end
  table.sort(visible,function(a,b)return a.time>b.time or a.time==b.time and a.name<b.name end)
 end
 if #visible==0 then if N.frame then N.frame:Hide()end;return end
 if not N.frame then createList()end
 local f=N.frame
 -- Arrange restores the original frame anchors when it removes the handles.
 -- Check the actual placement even if the saved coordinates haven't changed.
 if f.stormLayoutDragging~=true then
  local scale=(cfg.scale or 100)/100
  local x,y=(cfg.x or 320)/scale,(cfg.y or 120)/scale
  local point,parent,relative,px,py=f:GetPoint(1)
  if f:GetScale()~=scale then f:SetScale(scale)end
  if point~='TOPLEFT'or parent~=UIParent or relative~='CENTER'or math.abs(px-x)>.01 or math.abs(py-y)>.01 then
   f:ClearAllPoints();f:SetPoint('TOPLEFT',UIParent,'CENTER',x,y)
  end
 end
 local now=GetTime()
 for i,row in ipairs(rows)do
  local v=visible[i]
  if v~=row.entry and GameTooltip:IsOwned(row)then GameTooltip:Hide()end
  if v then
   if row.entry~=v or row.kind~=v.kind or row.level~=v.level or row.class~=v.class then
    row.entry,row.kind,row.level,row.class=v,v.kind,v.level,v.class
    local accent=E.ProgressBanners.NearbyColors[v.kind]
    row.back:SetVertexColor(.035,.045,.06,.24)
    row.flash:SetVertexColor(unpack(accent))
    row.icon:SetTexture('Interface\\Icons\\'..icons[v.kind])
    E.TextDisplays.PaintFeedBorder(row,iconSize,width,1,false,accent)
    row.name:SetText(E.FitUnitName and E.FitUnitName(row.name,v.name,width-iconSize-55)or v.name)
    local c=v.class and RAID_CLASS_COLORS[v.class]or v.level and v.level>0 and GetQuestDifficultyColor(v.level)
    if c then row.name:SetTextColor(c.r,c.g,c.b)else row.name:SetTextColor(unpack(accent))end
    row:EnableMouse(not preview);row:Show()
   end
   local age=v.time and math.max(0,now-v.time)or 0
   row.amount:SetText(age<1 and 'now'or math.floor(age)..'s')
   if preview then
    row:SetScript('OnUpdate',nil);row:SetAlpha(1);row.flash:SetAlpha(0)
    row:SetPoint('TOPLEFT',f,'TOPLEFT',0,row.y);row.offset=0
   else
    if now-v.alert<.85 or age>=25 then row:SetScript('OnUpdate',animate)end
    animate(row)
   end
  else row:SetScript('OnUpdate',nil);row.entry=nil;row:Hide()end
 end
 f:Show()
end
function N.Preview(on)
 cfg=E.Settings('nearby');preview=on~=false;paint()
end
function N.StopPreview()preview=false;paint()end
local function pruneQuestSpawns(now)
 if now<nextQuestCleanup then return end
 nextQuestCleanup=now+1
 for guid,spawn in pairs(questSpawns)do
  if now-spawn.time>=sightingLifetime and (not spawn.notice or now-spawn.notice>=questCooldown)then
   questSpawns[guid]=nil
  end
 end
 for key,notice in pairs(questNames)do
  if now-notice>=questCooldown then questNames[key]=nil end
 end
end
local function questSighting(key,guid,row,now)
 pruneQuestSpawns(now)
 if row and (row.kind~='quest'or now-row.time>=sightingLifetime)then row=nil end
 if not guid and row then guid=row.guid end
 if guid then
  local spawn=questSpawns[guid]
  local live=spawn and now-spawn.time<sightingLifetime
  local cooling=spawn and spawn.notice and now-spawn.notice<questCooldown
  if not spawn then
   spawn={key=key};questSpawns[guid]=spawn
  end
  -- Assign a name-only announcement to the first GUID that can identify it.
  local notice=questNames[key]
  if notice and now-notice<questCooldown then
   if not cooling then spawn.notice=notice end
   questNames[key]=nil
   cooling=true
  end
  spawn.time=now
  return guid,spawn,live or cooling or row and not row.guid and row.questNotice
 end
 local notice=questNames[key]
 if row or notice and now-notice<questCooldown then return nil,nil,true end
 -- An unidentified sighting could be a spawn that is still on cooldown.
 for _,spawn in pairs(questSpawns)do
  if spawn.key==key and spawn.notice and now-spawn.notice<questCooldown then return nil,nil,true end
 end
end
local elapsed=0
local function tick(self,dt)
 elapsed=elapsed+dt
 if elapsed<1 then return end
 elapsed=0
 local now=GetTime()
 pruneQuestSpawns(now)
 refreshGoals()
 for key,v in pairs(recent)do
  if now-v.time>=sightingLifetime or v.kind=='quest'and not (v.id and ids[v.id]or names[v.name])then recent[key]=nil end
 end
 if not next(recent)then self:SetScript('OnUpdate',nil)end
 if not preview then paint()end
 if menu and menu:IsShown()then menu.refresh()end
end
local function sight(name,guid,kind,level,class,player)
 if not name or name==''or name==UNKNOWNOBJECT then return end
 if not kind then
  if cfg.quests~=false then refreshGoals()end
  if not next(watch)and not names[name]then return end
 end
 local key=name:lower()
 if ignore[key]then return end
 local id
 if not kind then
  if watch[key]then kind='watch'
  elseif cfg.quests~=false and names[name]then
   if guid==''then guid=nil end
   id=guid and E.QuestModel and E.QuestModel.NPCId(guid)
   if id and ids[id]or not id and names[name]then kind='quest'end
  end
 end
 if not kind then return end
 local now=GetTime()
 local v=recent[key]
 local spawn,suppressed
 if kind=='quest'then guid,spawn,suppressed=questSighting(key,guid,v,now)end
 if v then
  if kind=='quest'and v.kind=='quest'then
   if now-v.time>=sightingLifetime or guid then v.questNotice=nil end
   v.guid,v.id=guid,id or guid and v.guid==guid and v.id or nil
  end
  v.time=now;v.level=level or v.level
  if kind=='quest'and v.kind=='quest'then
   if suppressed then return end
   level=v.level
  elseif kind~='stealth'or v.kind=='stealth'and now-v.alert<10 then return end
 else
  local count,oldest=0
  for _,other in pairs(recent)do
   count=count+1
   if not oldest or other.time<oldest.time then oldest=other end
  end
  if count>=64 then recent[oldest.key]=nil end
  v={name=name,key=key,id=id,guid=kind=='quest'and guid or nil};recent[key]=v
  if count==0 then driver:SetScript('OnUpdate',tick)end
 end
 v.kind,v.level,v.time,v.alert=kind,level,now,suppressed and now-1 or now
 if not class and guid and (kind=='player'or kind=='stealth')and GetPlayerInfoByGUID then
  class=select(2,GetPlayerInfoByGUID(guid))
 end
 v.class=class or v.class;v.player=player
 if not suppressed and (now>=nextNotice or kind=='stealth')then
  nextNotice=now+2
  if cfg.toast~=false then E.ProgressBanners.Clear('nearby');E.ProgressBanners.Show('nearby',labels[kind],name,kind)end
  if (cfg.sound or 1)>1 then E.AlertEffects.PlaySound(cfg.sound-1)end
  if kind=='quest'and (cfg.toast~=false or (cfg.sound or 1)>1)then
   if spawn then spawn.notice=now else questNames[key]=now;v.questNotice=true end
  end
 end
 if not preview then paint()end
end
function N.CheckPlates()
 local now=GetTime()
 if now<nextScan then return false end
 nextScan=now+.6
 refreshGoals()
 return next(names)or cfg.rares~=false or next(watch)
end
function N.Plate(name,guid,symbol)
 if guid and guid:find('^0x0')then return end
 sight(name,guid,cfg.rares~=false and symbol=='rares'and 'rare'or nil)
end
local function unitSeen(unit)
 if not UnitExists(unit)or UnitIsDeadOrGhost(unit)or UnitIsUnit(unit,'player')then return end
 local kind,class
 if UnitIsPlayer(unit)then
  if not pvp or not UnitCanAttack('player',unit)then return end
  if cfg.players~=false then kind='player'elseif not watch[(UnitName(unit)or ''):lower()]then return end
  class=select(2,UnitClass(unit))
 elseif cfg.rares~=false then
  local rank=UnitClassification(unit)
  if rank=='rare'or rank=='rareelite'then kind='rare'end
 end
 sight(UnitName(unit),UnitGUID(unit),kind,UnitLevel(unit),class,class~=nil)
end
local band=bit.band
local function combatant(guid,name,flags,hidden)
 if not flags or not name then return end
 if band(flags,0x440)==0x440 then
  if not pvp or band(flags,0x7)~=0 then return end
  if cfg.players==false and not hidden and not watch[name:lower()]then return end
  sight(name,guid,hidden and cfg.stealth~=false and 'stealth'or cfg.players~=false and 'player'or nil,nil,nil,true)
 elseif band(flags,0x800)~=0 and (next(watch)or names[name])then
  sight(name,guid)
 end
end
local function combat(_,event,src,sname,sflags,dst,dname,dflags,spell)
 if event=='UNIT_DIED'or event=='UNIT_DESTROYED'or event=='PARTY_KILL'then
  local key=dname and dname:lower()
  if key and recent[key]then recent[key]=nil;if not preview then paint()end end
  return
 end
 local hidden=(event=='SPELL_CAST_SUCCESS'or event=='SPELL_AURA_APPLIED')and stealth[spell]
 combatant(src,sname,sflags,hidden)
 if dst~=src then combatant(dst,dname,dflags,false)end
end
local events={PLAYER_TARGET_CHANGED='target',PLAYER_FOCUS_CHANGED='focus',UPDATE_MOUSEOVER_UNIT='mouseover'}
function N.ApplySettings(preserve)
 driver:UnregisterAllEvents();driver:SetScript('OnUpdate',nil);combatActive=false
 driver:RegisterEvent('PLAYER_ENTERING_WORLD')
 cfg=E.Settings('nearby')
 N.active=E.ModuleEnabled('nearby')and not IsInInstance()
 if not preserve or not N.active then wipe(recent)end
 wipe(names);wipe(ids);dirty=true;nextScan=0;nextNotice=0
 E.ProgressBanners.Clear('nearby')
 watch,ignore=parse(cfg.watch),parse(cfg.ignore)
 if N.active then
  pvp=playerFlagged()
  driver:RegisterEvent('UNIT_FLAGS');driver:RegisterEvent('UNIT_FACTION');driver:RegisterEvent('ZONE_CHANGED_NEW_AREA')
  stealth={[1784]=true,[1785]=true,[1786]=true,[1787]=true,[1856]=true,[1857]=true,[26889]=true,[5215]=true,[6783]=true,[9913]=true,[58984]=true}
  for event in pairs(events)do driver:RegisterEvent(event)end
  if cfg.quests~=false then driver:RegisterEvent('QUEST_LOG_UPDATE')end
  refreshGoals();syncCombat()
  for key,v in pairs(recent)do
   if ignore[key]or v.kind=='watch'and not watch[key]or v.kind=='quest'and not names[v.name]
    or v.kind=='rare'and cfg.rares==false or v.kind=='player'and cfg.players==false
    or v.kind=='stealth'and cfg.stealth==false then recent[key]=nil end
  end
  if next(recent)then driver:SetScript('OnUpdate',tick)end
 else preview=false end
 if menu and menu:IsShown()then menu.refresh()end
 paint()
end
local function questsChanged()
 if not N.active or cfg.quests==false then return end
 dirty=true
 driver:SetScript('OnUpdate',tick)
end
if hooksecurefunc then
 if AddQuestWatch then hooksecurefunc('AddQuestWatch',questsChanged)end
 if RemoveQuestWatch then hooksecurefunc('RemoveQuestWatch',questsChanged)end
end
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,...)
 if event=='COMBAT_LOG_EVENT_UNFILTERED'then combat(...)
 elseif events[event]then unitSeen(events[event])
 elseif event=='QUEST_LOG_UPDATE'then questsChanged()
 elseif event=='UNIT_FLAGS'or event=='UNIT_FACTION'or event=='ZONE_CHANGED_NEW_AREA'then
  if event~='ZONE_CHANGED_NEW_AREA'and (...)~='player'then return end
  local flagged=playerFlagged()
  if flagged~=pvp then pvp=flagged;syncCombat()
   if menu and menu:IsShown()then menu.refresh()end
   if not pvp then
    for key,v in pairs(recent)do if v.kind=='player'or v.kind=='stealth'or v.player then recent[key]=nil end end
    E.ProgressBanners.Clear('nearby');paint()
   end
  end
 else N.ApplySettings()end
end)
-- Create controls only on the first use of the minimap shortcut.
local function makeMenu()
 local W=E.ConfigWidgets
 local f=CreateFrame('Frame',nil,UIParent)
 f:Hide();f:SetSize(336,415);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG')
 C.SetArrangementPanelAppearance(f);C.ConfigureArrangementPanel(f)
 W.text(f,'Nearby targets',14,-11,15,280):SetTextColor(1,.82,.35)
 local status=W.text(f,'',14,-35,11,308)
 local toggles,buttons,lines={},{},{}
 local tab,offset='watch',0
 local function apply()
  N.ApplySettings(true)
 end
 for i,opt in ipairs({{'enabled','Enable Nearby'},{'showList','Recent sightings'},{'players','PvP players'},{'stealth','Stealth alerts'},{'rares','Rare creatures'},{'quests','Tracked quests'}})do
  local key=opt[1]
  local b=W.checkButton(f)
  b:SetPoint('TOPLEFT',10+156*((i-1)%2),-56-25*math.floor((i-1)/2))
  W.text(b,opt[2],23,-3,11,130)
  b:SetHitRectInsets(0,-125,0,0)
  b:SetScript('OnClick',function(self)cfg[key]=not not self:GetChecked();apply()end)
  toggles[key]=b
 end
 for i,opt in ipairs({{'watch','Watching'},{'ignore','Ignored'},{'auto','Quest targets'}})do
  local key=opt[1]
  local b=W.button(f,opt[2],102,function()tab=key;offset=0;f.refresh()end)
  b:SetPoint('TOPLEFT',12+(i-1)*105,-138);buttons[key]=b
 end
 local input=W.editBox(f,174,24);input:SetPoint('TOPLEFT',12,-171);input:SetMaxLetters(64)
 local function add(name)
  name=name and name:match('^%s*(.-)%s*$')
  if not name or name==''or name:find('[,;|]')or tab=='auto'then return end
  local key=name:lower()
  if cfg.nearbyPaused then cfg.nearbyPaused[key]=nil end
  local other=tab=='watch'and 'ignore'or 'watch'
  if parse(cfg[other])[key]then toggle(other,name)end
  if not parse(cfg[tab])[key]then toggle(tab,name)end
  input:SetText('');input:ClearFocus();offset=0;apply()
 end
 input:SetScript('OnEnterPressed',function(self)add(self:GetText())end)
 input:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 local addName=W.button(f,'Add',52,function()add(input:GetText())end);addName:SetPoint('TOPLEFT',189,-171)
 local target=W.button(f,'Target',80,function()add(UnitName('target'))end);target:SetPoint('TOPLEFT',244,-171)
 W.tip(target,'Add your current target to this list.')
 W.tip(input,'Enter an exact name and press Enter.')
 local hint=W.text(f,'Single targets from tracked quests',14,-177,11,304)
 local empty=W.text(f,'',15,-214,11,300)
 local counter=W.text(f,'',14,-383,11,130)
 local count=0
 local function scroll(delta)offset=math.max(0,math.min(count-6,offset+delta));f.refresh()end
 f:EnableMouseWheel(true);f:SetScript('OnMouseWheel',function(_,d)scroll(-d)end)
 local prev=W.button(f,'<',34,function()scroll(-6)end);prev:SetPoint('TOPLEFT',151,-377)
 local more=W.button(f,'>',34,function()scroll(6)end);more:SetPoint('TOPLEFT',189,-377)
 local settings=W.button(f,'Settings',96,function()
  f:Hide();E.OpenConfig();E.SelectConfigPage('nearby')
 end);settings:SetPoint('TOPLEFT',228,-377)
 for i=1,6 do
  local row=CreateFrame('Frame',nil,f);lines[i]=row
  row:SetPoint('TOPLEFT',12,-201-(i-1)*28);row:SetSize(312,27)
  row.label=W.text(row,'',3,-6,11,177);row.label:SetHeight(16)
  row.active=W.button(row,'On',48,function()
   local key=row.name:lower()
   cfg.nearbyPaused=cfg.nearbyPaused or {}
   cfg.nearbyPaused[key]=not cfg.nearbyPaused[key]or nil;apply()
  end)
  row.active:SetPoint('TOPRIGHT',-81,0)
  row.remove=W.button(row,'Remove',78,function()
   if tab=='auto'then toggle('ignore',row.name)
   else toggle(tab,row.name)end
   if cfg.nearbyPaused then cfg.nearbyPaused[row.name:lower()]=nil end
   apply()
  end)
  row.remove:SetPoint('TOPRIGHT')
 end
 local function show(control,value)if value then control:Show()else control:Hide()end end
 function f.refresh()
  local auto=tab=='auto'
  status:SetText(not cfg.enabled and 'Detection is off.'or not N.active and 'Paused in instances.'or pvp and 'PvP flagged · Open world'or 'Unflagged · Player alerts paused')
  for key,b in pairs(toggles)do
   local value=cfg[key]
   if value==nil then value=key~='enabled'and key~='showList'end
   b:SetChecked(value)
  end
  for key,b in pairs(buttons)do if key==tab then b:Disable()else b:Enable()end end
  show(input,not auto);show(target,not auto);show(addName,not auto);show(hint,auto)
  local list={}
  if auto then for name in pairs(names)do list[#list+1]=name end
  else for name in (cfg[tab]or ''):gmatch('[^,;]+')do list[#list+1]=name:match('^%s*(.-)%s*$')end end
  table.sort(list);count=#list;offset=math.max(0,math.min(offset,count-6))
  empty:SetText(count==0 and (auto and 'No active single targets.'or 'Add a name or your current target above.')or '')
  for i,row in ipairs(lines)do
   local name=list[offset+i];row.name=name;show(row,name)
   if name then
    local key=name:lower()
    row.label:SetText(E.FitUnitName and E.FitUnitName(row.label,name,177)or name);show(row.active,not auto)
    row.active:SetText(cfg.nearbyPaused and cfg.nearbyPaused[key]and 'Off'or 'On')
    row.remove:SetText(auto and (ignore[key]and 'Unignore'or 'Ignore')or 'Remove')
   end
  end
  counter:SetText(count==0 and '0 names'or (offset+1)..'–'..math.min(count,offset+6)..' of '..count)
  if offset==0 then prev:Disable()else prev:Enable()end
  if offset+6>=count then more:Disable()else more:Enable()end
 end
 f:HookScript('OnHide',function()input:ClearFocus()end)
 return f
end
function N.ToggleMenu()
 if menu and menu:IsShown()then menu:Hide();return end
 cfg=E.Settings('nearby')
 menu=menu or makeMenu()
 menu.refresh();C.ShowArrangementPanel(menu)
end
C.RegisterModule('nearby',N,{title='Nearby',description='Spot nearby threats and quest targets in the open world.',
 actions={{method='Unlock',label='Arrange frames'}},sections={
 {id='nearby_watch',title='Detection',fields={
  {key='players',label='Hostile players while PvP flagged',type='toggle',default=true},
  {key='stealth',label='Stealth and Vanish alerts',type='toggle',default=true,tooltip='Alert when a hostile player uses a stealth ability in combat log range.'},
  {key='rares',label='Rare creatures',type='toggle',default=true,tooltip='Check targets and mouseovers. Rare map tracking also identifies known rare nameplates.'},
  {key='quests',label='Single targets in tracked quests',type='toggle',default=true,tooltip='Watch tracked, unfinished single kills and unique item sources. Item sources require Questing.'},
  {type='action',method='ToggleMenu',label='Manage targets',tooltip='Add or pause names and review ignored or automatically tracked targets.'},
 }},
 {id='nearby_display',title='Alerts and list',fields={
  {key='toast',label='Show alert banners',type='toggle',default=true},
  {key='sound',label='Alert sound',type='select',menu=true,options=E.AlertEffects.SoundOptions,default=1},
  {key='showList',label='Show recent sightings',type='toggle',default=false,tooltip='Show up to six names for 30 seconds after the last sighting.'},
  {key='scale',label='List scale (%)',type='number',min=50,max=150,step=1,default=100},
 }},
}})
end
