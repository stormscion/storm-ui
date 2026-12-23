-- Independent HUD feeds for Loot & Progress and combat text.
do
local E,C=EpochModsStormscion,EpochModsStormscion.CPA
local M={feeds={},preview={}}
E.TextDisplays=M
C.modules.displays=M
local WHITE=[[Interface\Buttons\WHITE8X8]]
local iconLeft=3
M.unknownIcon=[[Interface\Icons\INV_Misc_QuestionMark]]
local defaults={
 loot={enabled=false,items=true,rolls=true,money=true,professions=true,skills=true,quests=true,history=false,
  minValue=0,x=210,y=30,scale=100,backdrop=12,rollX=-330,rollY=140,rollScale=100},
 banners={reputation=true,flightPaths=true},
 combat={enabled=false,incoming=true,outgoing=false,outcomes=true,icons=false,extras=false,
  incomingX=-175,incomingY=-85,outgoingX=110,outgoingY=40,scale=100,
  ready=false,readySpells='',readyX=-85,readyY=145},
}
M.defaults=defaults
if E.Profiles then E.Profiles.RegisterDefaults('displays',defaults)end
local function texture(frame,layer)
 local t=frame:CreateTexture(nil,layer);t:SetTexture(WHITE);return t
end
local function text(frame,point,x,width,justify,size)
 local f=frame:CreateFontString(nil,'OVERLAY');f:SetPoint(point,frame,point,x,0)
 f:SetWidth(width);f:SetJustifyH(justify);f:SetJustifyV('MIDDLE')
 if f.SetWordWrap then f:SetWordWrap(false)end
 C.Font(f,size,'OUTLINE')
 return f
end
local driver=CreateFrame('Frame')
M.driver=driver
local function position(feed)
 if not feed.root then return end
 local root=feed.root;local scale=feed.scale/100
 root:SetScale(scale);root:ClearAllPoints();root:SetPoint('TOPLEFT',UIParent,'CENTER',feed.x/scale,feed.y/scale)
end
function M.CreateFeedRow(feed,index,kind)
 if not feed.root then
  feed.root=CreateFrame('Frame',nil,UIParent);feed.root:SetSize(feed.width,feed.step*feed.capacity)
  feed.root:SetFrameStrata('LOW');feed.root:EnableMouse(false);position(feed)
 end
 local row=CreateFrame(kind or 'Frame',nil,feed.root);row:SetSize(feed.width,feed.step)
 row:SetPoint('TOPLEFT',feed.root,'TOPLEFT',0,-(index-1)*feed.step)
 row.back=texture(row,'BACKGROUND');row.back:SetPoint('TOPLEFT',row,'TOPLEFT',0,-1);row.back:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',0,1)
 row.icon=texture(row,'ARTWORK');row.icon:SetPoint('LEFT',row,'LEFT',iconLeft,0);row.icon:SetSize(feed.iconSize,feed.iconSize)
 row.icon:SetTexCoord(.08,.92,.08,.92)
 row.name=text(row,'LEFT',8,feed.width-15,'LEFT',feed.fontSize)
 row.amount=text(row,'RIGHT',-6,55,'RIGHT',feed.fontSize)
 row.amount:SetTextColor(.94,.94,.94,1)
 feed.rows[index]=row;return row
end
function M.NewFeed(key,capacity,width,step,iconSize,fontSize,scroll)
 local feed={key=key,rows={},capacity=capacity,width=width,step=step,iconSize=iconSize,fontSize=fontSize,scroll=scroll}
 M.feeds[key]=feed;return feed
end
function M.Place(feed,x,y,scale,backdrop)
 feed.x,feed.y,feed.scale,feed.backdrop=x,y,scale,backdrop or 0
 position(feed)
end
local function dismiss(row)
 if E.HideItemBorder then E.HideItemBorder(row.icon)end
 row:Hide();row.started=nil;row.sample=nil
end
local function clear(feed,samplesOnly)
 for _,row in ipairs(feed.rows)do if row.started and(not samplesOnly or row.sample)then dismiss(row)end end
end
function M.Clear(feed)clear(feed,false)end
local function updateRow(feed,row,index,now)
 if row.sample and M.preview[feed.group]==math.huge then
  if row.alpha~=1 then row:SetAlpha(1);row.alpha=1 end
  return false
 end
 local age=now-row.started
 if age>=row.duration then dismiss(row);return false end
 local alpha=math.max(0,math.min(1,age/.14,(row.duration-age)/row.fade))
 if row.alpha~=alpha then row:SetAlpha(alpha);row.alpha=alpha end
 if feed.scroll then
  local x=((index-1)%3-1)*17
  local y=-(index-1)*4+age/row.duration*feed.scroll
  row:SetPoint('TOPLEFT',feed.root,'TOPLEFT',x,y)
 end
 return true
end
local function tick(_,elapsed)
 local now=GetTime()
 local busy=false
 for group,ends in pairs(M.preview)do
  if now>=ends then M.StopPreview(group)elseif ends<math.huge then busy=true end
 end
 if M.LootTick and M.LootTick(now)then busy=true end
 if M.CombatTick and M.CombatTick(now,elapsed)then busy=true end
 for _,feed in pairs(M.feeds)do
  for index,row in ipairs(feed.rows)do
   if row.started and updateRow(feed,row,index,now)then busy=true end
  end
 end
 if not busy then driver:SetScript('OnUpdate',nil)end
end
function M.Wake()
 if not driver:GetScript('OnUpdate')then driver:SetScript('OnUpdate',tick)end
end
function M.FeedHidden(feed)
 local cfg=M.cfg and M.cfg[feed.group]
 return cfg and cfg.hiddenFeeds and cfg.hiddenFeeds[feed.key]==true or false
end
function M.SetFeedHidden(feed,hidden)
 local cfg=M.cfg[feed.group]
 cfg.hiddenFeeds=cfg.hiddenFeeds or {}
 cfg.hiddenFeeds[feed.key]=hidden or nil
 if hidden then for _,row in ipairs(feed.rows)do row:Hide()end end
end
function M.PaintFeedBorder(row,iconSize,width,itemQuality,quest,accent)
  local geometry=row.itemBorderGeometry
  if not geometry then
   -- The bag painter's foreground rim shares the icon's row and inherited alpha.
   geometry={anchor=row,drawWidth=iconSize,drawHeight=iconSize,
    offsetX=iconLeft+(iconSize-width)/2,offsetY=0}
   row.itemBorderGeometry=geometry
  end
  E.PaintItemBorder(row.icon,row,itemQuality,quest,geometry);E.SetItemBorderAlpha(row.icon,1)
  if accent and row.icon.epochLootBorder then
   for _,edge in ipairs(row.icon.epochLootBorder)do edge:SetVertexColor(unpack(accent))end
  end
end
function M.Show(feed,label,icon,amount,r,g,b,quest,crit,sample,progress,itemQuality)
 local hidden=M.FeedHidden(feed)
 if hidden and not sample then return end
 local index,oldest,oldTime
 for i=1,feed.capacity do
  local row=feed.rows[i]
  if not row or not row.started then index=i;break end
  if not oldTime or row.started<oldTime then oldest,oldTime=i,row.started end
 end
 index=index or oldest
 local row=feed.rows[index]or M.CreateFeedRow(feed,index)
 row.started,row.sample=GetTime(),sample
 row.duration=sample and 8 or feed.scroll and(crit and 1.6 or 1.35)or 3.5
 row.fade=feed.scroll and .38 or .55
 if sample and M.preview[feed.group]==math.huge then
  row:ClearAllPoints();row:SetPoint('TOPLEFT',feed.root,'TOPLEFT',0,-(index-1)*feed.step)
 end
 if feed.group=='loot'and row.back.SetGradientAlpha then
  -- Ease into the icon, then feather out across the text. Reuse both
  -- textures when a row is recycled and respect the backdrop slider.
  if not row.tail then
   row.back:ClearAllPoints()
   row.back:SetPoint('TOPLEFT',row,'TOPLEFT',0,-1)
   row.back:SetPoint('BOTTOMLEFT',row,'BOTTOMLEFT',0,1)
   row.back:SetWidth(iconLeft+feed.iconSize)
   row.tail=texture(row,'BACKGROUND')
   row.tail:SetPoint('TOPLEFT',row.back,'TOPRIGHT',0,0)
   row.tail:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',0,1)
  end
  if row.shade~=feed.backdrop then
   local alpha=feed.backdrop/100
   row.back:SetGradientAlpha('HORIZONTAL',.07,.065,.05,0,.035,.045,.065,alpha)
   row.tail:SetGradientAlpha('HORIZONTAL',.035,.045,.065,alpha,.055,.065,.09,0)
   row.shade=feed.backdrop
  end
 else row.back:SetVertexColor(.035,.045,.06,feed.backdrop/100)end
 local inset=icon and feed.iconSize+10 or feed.group=='loot'and iconLeft or 6
 local nameWidth=feed.width-inset-(amount and 54 or 6)
 local progressWidth
 if progress then
  if not row.progress then
   row.progress=text(row,'LEFT',0,55,'LEFT',feed.fontSize)
   row.progress:SetTextColor(.94,.94,.94,1)
  end
  row.progress:SetText(progress)
  progressWidth=math.ceil(row.progress:GetStringWidth())+1
  nameWidth=math.max(1,nameWidth-progressWidth-5)
 elseif row.progress then row.progress:Hide()end
 row.name:ClearAllPoints();row.name:SetPoint('LEFT',row,'LEFT',inset,0)
 row.name:SetWidth(nameWidth)
 C.Font(row.name,feed.fontSize+(crit and 5 or 0),'OUTLINE')
 row.name:SetText(label);row.name:SetTextColor(r or 1,g or 1,b or 1,1)
 if progressWidth then
  local offset=inset+math.min(nameWidth,row.name:GetStringWidth())+5
  row.progress:ClearAllPoints();row.progress:SetPoint('LEFT',row,'LEFT',offset,0)
  row.progress:SetWidth(progressWidth);row.progress:Show()
 end
 row.amount:SetText(amount or '')
 if icon then row.icon:SetTexture(icon);row.icon:Show()else row.icon:Hide()end
 if icon and (quest or itemQuality~=nil) and E.PaintItemBorder then
  M.PaintFeedBorder(row,feed.iconSize,feed.width,itemQuality,quest)
 elseif E.HideItemBorder then E.HideItemBorder(row.icon)end
 updateRow(feed,row,index,row.started)
 if hidden then row:Hide()else row:Show()end
 M.Wake()
 return row
end
function M.StopPreview(group)
 if not group then M.StopPreview('loot');M.StopPreview('combat');return end
 M.preview[group]=nil
 if group=='loot'and M.Rolls and M.Rolls.preview then M.Rolls.Preview(false)end
 for _,feed in pairs(M.feeds)do
  if feed.group==group then clear(feed,true)end
 end
end
function M.TogglePreview(group,hold)
 if InCombatLockdown and InCombatLockdown()then return false,'Start the preview outside combat.'end
 if M.preview[group]then M.StopPreview(group);return true end
 if not M.cfg then M.ApplySettings()end
 M.preview[group]=hold and math.huge or GetTime()+7
 if group=='loot'then M.PreviewLoot()else M.PreviewCombat()end
 M.Wake();return true
end
function M.CanPreview()
 local cfg=E.Settings('displays')
 return cfg.loot and cfg.loot.enabled or not E.CombatTextLoader and cfg.combat and cfg.combat.enabled
end
function M.Preview(value)
 if value and not M.CanPreview()then return false end
 M.StopPreview()
 if not value then return false end
 local cfg=E.Settings('displays')
 if cfg.loot and cfg.loot.enabled then M.TogglePreview('loot')end
 if not E.CombatTextLoader and cfg.combat and cfg.combat.enabled then M.TogglePreview('combat')end
 return true
end
function M.ApplySettings()
 M.cfg=E.Settings('displays');C.MergeMissing(M.cfg,defaults)
 if E.ProgressBanners then E.ProgressBanners.ApplySettings(M.cfg.banners)end
 local lootWas=M.preview.loot;local combatWas=M.preview.combat
 M.ApplyLoot(M.cfg.loot);M.ApplyCombat(M.cfg.combat)
 if lootWas and GetTime()<lootWas then M.PreviewLoot()end
 if combatWas and GetTime()<combatWas then M.PreviewCombat()end
end
function M.Register(events,enabled)
 for _,event in ipairs(events)do
  if enabled then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
 end
end
driver:SetScript('OnEvent',function(_,event,...)
 if event=='PLAYER_LOGIN'then M.ApplySettings()
 elseif event=='PLAYER_REGEN_DISABLED'then M.StopPreview()
 elseif event=='COMBAT_LOG_EVENT_UNFILTERED'then M.CombatLog(...)
 elseif event=='SPELL_UPDATE_COOLDOWN'or event=='UNIT_SPELLCAST_SUCCEEDED'or event=='SPELLS_CHANGED' then M.CombatEvent(event,...)
 else M.LootEvent(event,...)end
end)
driver:RegisterEvent('PLAYER_LOGIN')
driver:RegisterEvent('PLAYER_REGEN_DISABLED')
end

