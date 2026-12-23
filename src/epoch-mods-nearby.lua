do
local E=EpochModsStormscion
local C=E.CPA
local N={}
E.Nearby=N
local driver=CreateFrame('Frame')
local cfg,watch,ignore,stealth
local recent,rows={},{}
local sightingLifetime=30
local objectives,ids,names=nil,{},{}
local notices,character,questLog,completeLog,logReady
local accepted,logRevision={},0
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

local function normalized(name)return name:lower():gsub('^%s+',''):gsub('%s+$',''):gsub('%s+',' ')end
local function questStorage(create)
 local db=EpochModsStormscionDB
 if not db or not character then return end
 if create then
  db.nearbyQuestNotices=db.nearbyQuestNotices or {}
  db.nearbyQuestNotices[character]=db.nearbyQuestNotices[character]or {}
 end
 return db.nearbyQuestNotices and db.nearbyQuestNotices[character]
end
local function finished(value)return value==true or value==1 end
-- Use the complete, unfiltered log to retire notices, including for unwatched quests.
function N.QuestSnapshot(rows,revision)
 if revision and revision~=logRevision then return end
 if not next(rows)and not logReady then return end
 for id in pairs(accepted)do
  if notices then notices[id]=nil end
  accepted[id]=nil
 end
 if not notices then return end
 for id,goals in pairs(notices)do
  local quest=rows[id]
  if not quest or quest.done then notices[id]=nil
  else
   for _,line in pairs(quest.lines)do
    if line.slot and (line.done or line.current and line.count and line.count>0 and line.current>=line.count)then
     goals[line.slot]=nil
    end
   end
   for ref in pairs(quest.nearbyCompleted or {})do
    if type(goals[ref])=='table'then goals[ref]=nil end
   end
   for ref,slot in pairs(goals)do
    if type(slot)=='number'and not goals[slot]then goals[ref]=nil end
   end
   if not next(goals)then notices[id]=nil end
  end
 end
end
function N.QuestLogRevision()return logRevision end
function N.UsesQuestGoals()return N.active and cfg.quests~=false end
local function readQuestLog()
 local rows={}
 if not GetNumQuestLogEntries then return rows end
 local entries,total=GetNumQuestLogEntries()
 local count,complete=0,true
 for index=1,entries do
  local title,_,_,_,header,_,done,_,id=GetQuestLogTitle(index)
  if not finished(header)then
   if title and id and id>0 and not rows[id]then
    count=count+1
    local lines={}
    for slot=1,GetNumQuestLeaderBoards(index)or 0 do
     local label,kind,ended=GetQuestLogLeaderBoard(slot,index)
     local name,current,required
     if label then name,current,required=label:match('^%s*(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$')end
     current,required=tonumber(current),tonumber(required)
     local objectiveDone=finished(ended)or required and required>0 and current>=required
     local target=kind=='monster'and current==0 and required==1 and name:gsub(' slain$',''):gsub(' killed$','')
     lines[slot]={slot=slot,done=objectiveDone,name=target}
    end
    rows[id]={lines=lines,done=finished(done),failed=done==-1,watched=IsQuestWatched and finished(IsQuestWatched(index))}
   else complete=false end
  end
 end
 if complete and total==count then N.QuestSnapshot(rows)end
 return rows,complete and total==count
end
local function addGoal(id,slot,name,npc,ref)
 local key=normalized(name)
 if key==''then return end
 local goals=notices and notices[id]
 if goals and ref then
  local saved=goals[ref]
  if slot==ref and type(saved)=='number'then slot=saved end
  if slot~=ref then
   if type(saved)=='table'then
    goals[slot]=goals[slot]or {}
    for source,value in pairs(saved)do goals[slot][source]=value end
   end
   if goals[slot]then goals[ref]=slot end
  end
 end
 local goal={quest=id,slot=slot,ref=ref,label=name,name=key,npc=npc}
 if not names[key]then names[key]={}end
 names[key][#names[key]+1]=goal
 if npc then
  if not ids[npc]then ids[npc]={}end
  ids[npc][#ids[npc]+1]=goal
 end
end
-- The quest model replaces its index on rebuild. Never load a data pack for detection.
local function refreshGoals()
 local units=E.QuestModel and E.QuestModel.units
 if units==objectives and not dirty then return end
 if dirty and (N.UsesQuestGoals()or notices and next(notices))then questLog,completeLog=readQuestLog()end
 objectives,dirty=units,nil
 wipe(ids);wipe(names)
 if not N.UsesQuestGoals()then syncCombat();return end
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
    local quest=questLog[d.quest.id]
    local status=line and quest and quest.lines[line.slot]
    if d.quest.id and (quest or not completeLog)and (not quest or not (quest.done or quest.failed))
     and (watched and watched[d.quest.id]or not watched and (quest and quest.watched or not quest and d.quest.watched))
     and d.style=='objective'and r.role=='A'and not d.quest.failed and not d.quest.done and not d.dialogue and not d.observation
     and not (line and line.done)and not (status and status.done)and (line and line.count or r.count)==1 then
     local name
     if r.kind=='U'then name=r.name
     elseif r.kind=='I'and tonumber(r.units)==id and E.QuestData then
      for _,source in ipairs(E.QuestData.Sources(r)or {})do
       if source.kind=='U'and source.id==id then name=source.name;break end
      end
     end
     if name and name~=''then
      local ref=r.kind..r.id
      addGoal(d.quest.id,line and line.slot or ref,name,id,ref)
     end
    end
   end
  end
 else
  for id,quest in pairs(questLog)do
   if not quest.done and not quest.failed and (watched and watched[id]or not watched and quest.watched)then
    for slot,line in pairs(quest.lines)do
     if line.name and not line.done then addGoal(id,slot,line.name)end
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
local function questNotice(goal,id,save)
 local name=goal.name
 local goals=notices and notices[goal.quest]
 local seen=goals and goals[goal.slot]
 if seen then
  if id then
   if seen[name]then seen[name]=nil;seen[id]=name end
   if seen[id]then return true end
  else
   if seen[name]then return true end
   for source,label in pairs(seen)do
    if type(source)=='number'and label==name then return true end
   end
  end
 end
 if not save then return end
 notices=notices or questStorage(true)
 if not notices then return end
 goals=goals or {};notices[goal.quest]=goals
 seen=seen or {};goals[goal.slot]=seen
 if goal.ref and goal.ref~=goal.slot then goals[goal.ref]=goal.slot end
 if id then seen[id]=name else seen[name]=true end
end
local function questMatches(name,id)
 local matched,pending
 local function visit(goal)
  matched=true
  if not questNotice(goal,id)then
   pending=pending or {};pending[#pending+1]=goal
  end
 end
 if id then for _,goal in ipairs(ids[id]or {})do visit(goal)end end
 for _,goal in ipairs(names[name]or {})do
  if not id or not goal.npc then visit(goal)end
 end
 return matched,pending
end
local function announceQuest(name)
 local sound=cfg.sound or 1
 local played,result
 if sound>1 then played,result=E.AlertEffects.PlaySound(sound-1)end
 played=played and result~=false
 if cfg.toast==false then return played end
 local banners=E.ProgressBanners
 banners.Warm()
 local banner=StormUIProgressBanner
 if played or banner and (not banner:IsShown()or banner.kind=='nearby')then
  banners.Clear('nearby')
  -- In banner-only mode, wait for room to display the toast immediately.
  if played or not banner:IsShown()then banners.Show('nearby',labels.quest,name,'quest')end
  return played or banner:IsShown()and banner.kind=='nearby'
 end
end
local function deliverQuestNotice(entry,id,pending,now)
 entry.pending,entry.pendingId=nil,nil
 if not pending then return end
 if now>=nextNotice and announceQuest(entry.name)then
  nextNotice=now+2;entry.alert=now
  for _,goal in ipairs(pending)do questNotice(goal,id,true)end
  return true
 end
 if cfg.toast~=false or (cfg.sound or 1)>1 then entry.pending,entry.pendingId=true,id end
end
local elapsed=0
local function tick(self,dt)
 elapsed=elapsed+dt
 if elapsed<1 then return end
 elapsed=0
 local now=GetTime()
 refreshGoals()
 for key,v in pairs(recent)do
  if now-v.time>=sightingLifetime or v.kind=='quest'and not (v.id and ids[v.id]or names[normalized(v.name)])then recent[key]=nil
  elseif v.kind=='quest'and v.pending and now>=nextNotice then
   local id=v.pendingId
   local _,pending=questMatches(normalized(v.name),id)
   deliverQuestNotice(v,id,pending,now)
  end
 end
 if not next(recent)then self:SetScript('OnUpdate',nil)end
 if not preview then paint()end
 if menu and menu:IsShown()then menu.refresh()end
end
local function sight(name,guid,kind,level,class,player)
 if not name or name==''or name==UNKNOWNOBJECT then return end
 if not kind then
  if cfg.quests~=false then refreshGoals()end
  if not next(watch)and not next(names)then return end
 end
 local key=name:lower()
 if ignore[key]then return end
 local id,pending
 if not kind then
  if watch[key]then kind='watch'
  elseif cfg.quests~=false then
   if guid==''then guid=nil end
   id=guid and E.QuestModel and E.QuestModel.NPCId(guid)
   if not id and guid and (guid:find('^0xF13')or guid:find('^0xF15'))then id=tonumber(guid:sub(7,12),16)end
   local matched
   matched,pending=questMatches(normalized(name),id)
   if matched then kind='quest'end
  end
 end
 if not kind then return end
 local now=GetTime()
 local v=recent[key]
 local quest=kind=='quest'
 local repeated=v and v.kind=='quest'and quest
 if v then
  v.time=now;v.level=level or v.level
  if repeated then
   v.guid,v.id=guid or v.guid,id or not guid and v.id or nil
   level=v.level
  elseif kind~='stealth'or v.kind=='stealth'and now-v.alert<10 then return end
 else
  local count,oldest=0
  for _,other in pairs(recent)do
   count=count+1
   if not oldest or other.time<oldest.time then oldest=other end
  end
  if count>=64 then recent[oldest.key]=nil end
  v={name=name,key=key,id=id,guid=quest and guid or nil};recent[key]=v
  if count==0 then driver:SetScript('OnUpdate',tick)end
 end
 v.kind,v.level,v.time=kind,level,now
 if not class and guid and (kind=='player'or kind=='stealth')and GetPlayerInfoByGUID then
  class=select(2,GetPlayerInfoByGUID(guid))
 end
 v.class=class or v.class;v.player=player
 if quest then
  if deliverQuestNotice(v,id,pending,now)then repeated=false end
  v.alert=v.alert or now-1
 elseif now>=nextNotice or kind=='stealth'then
  nextNotice=now+2
  if cfg.toast~=false then E.ProgressBanners.Clear('nearby');E.ProgressBanners.Show('nearby',labels[kind],name,kind)end
  if (cfg.sound or 1)>1 then E.AlertEffects.PlaySound(cfg.sound-1)end
 end
 if not quest then v.alert=now end
 if not preview and not repeated then paint()end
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
 elseif band(flags,0x800)~=0 and (next(watch)or next(names))then
  sight(name,guid)
 end
end
local function combat(_,event,src,sname,sflags,dst,dname,dflags,spell)
 if event=='UNIT_DIED'or event=='UNIT_DESTROYED'or event=='PARTY_KILL'then
  local key=dname and dname:lower()
  local entry=key and recent[key]
  if entry and (entry.kind~='quest'or not entry.guid or entry.guid==dst)then
   recent[key]=nil;if not preview then paint()end
  end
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
 local name,realm=UnitName and UnitName('player'),GetRealmName and GetRealmName()
 local who=name and realm and name..' - '..realm
 if who~=character then logReady=nil;wipe(accepted);logRevision=logRevision+1 end
 character=who;notices=questStorage()
 N.active=E.ModuleEnabled('nearby')and not IsInInstance()
 if not preserve or not N.active then wipe(recent)end
 wipe(names);wipe(ids);dirty=true;nextScan=0;nextNotice=0
 E.ProgressBanners.Clear('nearby')
 watch,ignore=parse(cfg.watch),parse(cfg.ignore)
 if N.active and cfg.quests~=false or notices and next(notices)then
  driver:RegisterEvent('QUEST_LOG_UPDATE')
  driver:RegisterEvent('QUEST_WATCH_UPDATE')
  driver:RegisterEvent('QUEST_ACCEPTED')
 end
 refreshGoals()
 if N.active then
  pvp=playerFlagged()
  driver:RegisterEvent('UNIT_FLAGS');driver:RegisterEvent('UNIT_FACTION');driver:RegisterEvent('ZONE_CHANGED_NEW_AREA')
  stealth={[1784]=true,[1785]=true,[1786]=true,[1787]=true,[1856]=true,[1857]=true,[26889]=true,[5215]=true,[6783]=true,[9913]=true,[58984]=true}
  for event in pairs(events)do driver:RegisterEvent(event)end
  syncCombat()
  for key,v in pairs(recent)do
   if ignore[key]or v.kind=='watch'and not watch[key]or v.kind=='quest'and not (v.id and ids[v.id]or names[normalized(v.name)])
    or v.kind=='rare'and cfg.rares==false or v.kind=='player'and cfg.players==false
    or v.kind=='stealth'and cfg.stealth==false then recent[key]=nil end
  end
  if next(recent)then driver:SetScript('OnUpdate',tick)end
 else preview=false end
 if menu and menu:IsShown()then menu.refresh()end
 paint()
end
local function questsChanged()
 if not (N.active and cfg.quests~=false or notices and next(notices))then return end
 dirty=true;logRevision=logRevision+1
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
 elseif event=='QUEST_LOG_UPDATE'then logReady=true;questsChanged()
 elseif event=='QUEST_WATCH_UPDATE'then questsChanged()
 elseif event=='QUEST_ACCEPTED'then
  local index,id=...
  id=id or index and select(9,GetQuestLogTitle(index))
  if id and notices and notices[id]then accepted[id]=true end
  questsChanged()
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
 else logReady=nil;logRevision=logRevision+1;N.ApplySettings()end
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
  if auto then for _,goals in pairs(names)do list[#list+1]=goals[1].label end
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
