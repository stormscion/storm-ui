-- Observe the native roll dialog and localized loot chat. Never submit a roll.
do
local E=EpochModsStormscion
local M,C=E.TextDisplays,E.CPA
local history,formats={},{}
local R={history=history}
M.Rolls=R
local actions={'Need','Greed','Disenchant','Pass'}
local buttons={'needButton','greedButton','disenchantButton','passButton'}
local events={'START_LOOT_ROLL','CANCEL_LOOT_ROLL'}
local diceTexture=[[Interface\Buttons\UI-GroupLoot-Dice-Up]]
local whiteTexture=[[Interface\Buttons\WHITE8X8]]
local panel,card,render
local open={}
local function colored(name,v,fallbackClass)
 local class=v and v.class or fallbackClass
 local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
 return c and ('|cff%02x%02x%02x%s|r'):format(c.r*255,c.g*255,c.b*255,name)or name
end
local function score(n)
 if not n then return ''end
 return ' '..(n>=75 and '|cff71e68a'or n<=25 and '|cffff8270'or '|cffefd594')..n..'|r'
end
local function playerClass(name)
 if not UnitClass then return end
 local raid=GetNumRaidMembers()
 for i=0,raid>0 and raid or GetNumPartyMembers()do
  local unit=i==0 and 'player'or (raid>0 and 'raid'or 'party')..i
  if UnitName(unit)==name then return select(2,UnitClass(unit))end
 end
end
local function add(key,kind,choice,player,item,number)
 local f=M.CompileLootFormat(_G['LOOT_ROLL_'..key],true)
 if not f then return end
 f.kind,f.choice=kind,choice
 f.player,f.item,f.number=f.order[player],f.order[item],f.order[number]
 formats[#formats+1]=f
end
local function prepare()
 -- Match detailed messages before the shorter generic winner patterns.
 for i,suffix in ipairs({'NEED','GREED','DE'})do
  add('YOU_WON_NO_SPAM_'..suffix,'won',i,nil,2,1)
  add('WON_NO_SPAM_'..suffix,'won',i,1,3,2)
  add('ROLLED_'..suffix,'rolled',i,3,2,1)
 end
 add('YOU_WON','won',nil,nil,1)
 add('WON','won',nil,1,2)
 add('ALL_PASSED','passed',nil,nil,1)
 add('PASSED_SELF_AUTO','vote',4,nil,1)
 add('PASSED_AUTO','vote',4,1,2)
 add('PASSED_AUTO_FEMALE','vote',4,1,2)
 for i,key in ipairs({'NEED','GREED','DISENCHANT','PASSED'})do
  add(key..'_SELF','vote',i,nil,1)
  add(key,'vote',i,1,2)
 end
end
local function itemKey(link)return link and link:match('|H(item:%d+[^|]*)|h')end
local function byID(id)
 if id then for _,r in ipairs(history)do if id==r.id then return r end end end
end
local function newRoll(id,link)
 local r={id=id,link=link,key=itemKey(link),votes={},counts={0,0,0,0},expires=GetTime()+180}
 if id and GetLootRollItemInfo then
  local icon,_,_,quality=GetLootRollItemInfo(id)
  r.icon,r.quality=icon,quality
 end
 table.insert(history,1,r)
 history[13]=nil
 if id then open[#open+1]=r end
 return r
end
local function describe(r)
 if r.passed then return 'All passed' end
 if r.winner then
  local v=r.votes[r.winner]
  return '|cffffd45cWinner|r  '..colored(r.winner,v,r.winnerClass)..(v and ('  ·  '..actions[v.choice]..score(v.number))or '')
 end
 -- Arrangement samples have no deadline and never expire.
 return r.expires and GetTime()>r.expires and 'No result' or 'Rolling'
end
local function names(r,i)
 if r.names and r.names[i]then return r.names[i]end
 local list={}
 for name,v in pairs(r.votes)do
  if v.choice==i then list[#list+1]=colored(name,v)..score(v.number)end
 end
 table.sort(list)
 r.names=r.names or {}
 r.names[i]=table.concat(list,', ')
 return r.names[i]
end
local function details(r,only)
 for i,kind in ipairs(actions)do
  if (not only or i==only)and r.counts[i]>0 then
   GameTooltip:AddLine(kind..'  '..r.counts[i],1,.81,.32)
   GameTooltip:AddLine(names(r,i),.94,.94,.94,true)
  end
 end
 GameTooltip:Show()
end
local function badge(button,i)
 local count=button:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
 C.Font(count,11,'THICKOUTLINE')
 count:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',0,0)
 button:HookScript('OnEnter',function(self)
  local r=R.enabled and byID(self:GetParent().rollID)
  if r and r.counts[i]>0 then
   if not GameTooltip:IsOwned(self)then GameTooltip:SetOwner(self,'ANCHOR_RIGHT')end
   details(r,i)
  end
 end)
 button:HookScript('OnLeave',function(self)if GameTooltip:IsOwned(self)then GameTooltip:Hide()end end)
 button.stormRollCount=count
 return count
end
local function updateFrame(frame)
 local r=R.enabled and byID(frame.rollID)
 for i,key in ipairs(buttons)do
  local b=frame[key]
  if b then
   local count=b.stormRollCount
   if r and not r.cancelled and r.counts[i]>0 then
    count=count or badge(b,i);count:SetText(r.counts[i]);count:Show()
   elseif count then count:Hide()end
  end
 end
end
-- Keep one prompt-sized footprint even with several simultaneous drops.
local sample={link='|cff0070dd[Stormforged Blade]|r',counts={2,1,0,2},votes={
 Aria={choice=1,class='MAGE',number=93},Bram={choice=1,class='WARRIOR',number=19},
 Vale={choice=2,class='DRUID'},Rin={choice=4,class='ROGUE'},Mira={choice=4,class='PRIEST'}}}
local function position(p)
 local d=M.cfg.loot
 local scale=(d.rollScale or 100)/100
 p:SetScale(scale)
 local x,y=d.rollX or -330,d.rollY or 140
 if not d.rollPlaced then
  local f=GroupLootFrame1
  if f and f:GetRight()then
   local ratio=f:GetEffectiveScale()/UIParent:GetEffectiveScale()
   local w=UIParent:GetWidth()
   local half=132*scale+5
   local _,cy=f:GetCenter()
   x=f:GetRight()*ratio+half
   if x+half>w then x=f:GetLeft()*ratio-half end
   x,y=x-w/2,cy*ratio-UIParent:GetHeight()/2
  end
 end
 p.baseX,p.baseY=x,y
 p:ClearAllPoints();p:SetPoint('CENTER',UIParent,'CENTER',x/scale,y/scale)
end
local function panelArt(frame)
 local shade=frame:CreateTexture(nil,'BACKGROUND')
 shade:SetTexture(whiteTexture);shade:SetAllPoints(frame)
 shade:SetGradientAlpha('HORIZONTAL',.055,.067,.089,.94,.022,.029,.044,.68)
 for _,edge in ipairs({'TOP','BOTTOM','LEFT','RIGHT'})do
  local line=frame:CreateTexture(nil,'BORDER')
  line:SetTexture(whiteTexture);line:SetVertexColor(.43,.48,.56,.30)
  if edge=='TOP'or edge=='BOTTOM'then
   line:SetHeight(1)
   line:SetPoint(edge..'LEFT',frame,edge..'LEFT');line:SetPoint(edge..'RIGHT',frame,edge..'RIGHT')
  else
   line:SetWidth(1)
   line:SetPoint('TOP'..edge,frame,'TOP'..edge,0,-1);line:SetPoint('BOTTOM'..edge,frame,'BOTTOM'..edge,0,1)
  end
 end
end
local function dice(frame,size,x,y)
 local icon=frame:CreateTexture(nil,'ARTWORK')
 icon:SetTexture(diceTexture);icon:SetSize(size,size);icon:SetPoint('TOPLEFT',frame,'TOPLEFT',x,y)
end
local function winnerShade(row)
 local shade=row:CreateTexture(nil,'BACKGROUND')
 shade:SetTexture(whiteTexture);shade:SetAllPoints(row)
 shade:SetGradientAlpha('HORIZONTAL',.66,.46,.17,.27,.40,.28,.12,0)
 return shade
end
local function makeCard()
 local p=CreateFrame('Frame',nil,UIParent)
 p:SetSize(264,84);p:SetFrameStrata('DIALOG');p:SetClampedToScreen(true)
 panelArt(p)
 local function button(x,y,width,fn)
  local b=CreateFrame('Button',nil,p)
  b:SetPoint('TOPLEFT',x,-y);b:SetSize(width,15)
  local s=b:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  C.Font(s,11,'OUTLINE');s:SetAllPoints(b);s:SetJustifyH('LEFT');s:SetWordWrap(false)
  b.label=s
  if fn then b:SetScript('OnClick',fn);b:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])end
  return b
 end
 p.title=button(7,4,230,function()if p.roll.link then HandleModifiedItemClick(p.roll.link)end end)
 dice(p.title,15,0,0)
 p.title.label:ClearAllPoints()
 p.title.label:SetPoint('LEFT',p.title,'LEFT',18,0);p.title.label:SetPoint('RIGHT',p.title,'RIGHT')
 p.title:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  if p.roll.key then GameTooltip:SetHyperlink(p.roll.link)else GameTooltip:AddLine(p.roll.link or 'Loot roll')end
  GameTooltip:AddLine(describe(p.roll),1,.85,.4);details(p.roll)
 end)
 p.title:SetScript('OnLeave',function()GameTooltip:Hide()end)
 local function page(step)
  p.roll=open[(p.index-1+step)%#open+1];render()
 end
 p.prev=button(187,4,14,function()page(-1)end);p.prev.label:SetText('<')
 p.page=button(201,4,28)
 p.next=button(229,4,13,function()page(1)end);p.next.label:SetText('>')
 local close=CreateFrame('Button',nil,p,'UIPanelCloseButton')
 close:SetPoint('TOPRIGHT',1,1);close:SetSize(23,23)
 close:SetScript('OnClick',function()if not R.preview then table.remove(open,p.index);render()end end)
 p.close=close
 p.scroll=p:CreateTexture(nil,'OVERLAY')
 p.scroll:SetTexture(1,.8,.35,.8)
 p.rows={}
 for i=1,4 do
  local b=button(7,19+(i-1)*15,248,function(self)
   if self.pass then p.roll.expanded=not p.roll.expanded;render()end
  end)
  p.rows[i]=b
 end
 p.winnerShade=winnerShade(p.rows[1])
 p:EnableMouseWheel(true)
 p:SetScript('OnMouseWheel',function(_,delta)
  p.roll.offset=math.max(0,(p.roll.offset or 0)-delta);render()
 end)
 return p
end
local function expire(self)
 if GetTime()>=self.untilTime then render()end
end
local function lines(r)
 local list={}
 for i,kind in ipairs(actions)do
  if i~=3 or r.counts[i]>0 then
   local label=(i==4 and (r.expanded and '- 'or '+ ')or '')..kind..' '..r.counts[i]
   local line='|cffe5c178'..label..'|r  '
   local width=#label+2
   if i~=4 or r.expanded then
    local sorted={}
    for name,v in pairs(r.votes)do if v.choice==i then sorted[#sorted+1]=name end end
    table.sort(sorted,function(a,b)
     local x,y=r.votes[a].number or 0,r.votes[b].number or 0
     if x==y then return a<b end
     return x>y
    end)
    for _,name in ipairs(sorted)do
     local v=r.votes[name]
     local length=#name+(v.number and 4 or 0)+2
     if width+length>37 then list[#list+1]={line,i};line='  ';width=2 end
     line=line..colored(name,v)..score(v.number)..'  ';width=width+length
    end
   end
   list[#list+1]={line,i}
  end
 end
 return list
end
render=function()
 local now,deadline=GetTime()
 for i=#open,1,-1 do
  local r=open[i]
  local t=r.finished and r.finished+6 or r.expires
  if not r.keep and now>=t then table.remove(open,i)
  elseif not r.keep and (not deadline or t<deadline)then deadline=t end
 end
 if not R.preview and #open==0 then if card then card:Hide();card.roll=nil end;return end
 card=card or makeCard()
 local p=card
 p.untilTime=deadline
 p:SetScript('OnUpdate',deadline and expire or nil)
 local index=1
 for i,r in ipairs(open)do if r==p.roll then index=i end end
 local r=R.preview and sample or open[index]
 if p.roll~=r and GameTooltip and GameTooltip:IsOwned(p.title)then GameTooltip:Hide()end
 p.roll,p.index=r,index
 position(p)
 local many=not R.preview and #open>1
 for _,b in ipairs({p.prev,p.page,p.next})do if many then b:Show()else b:Hide()end end
 p.page.label:SetText(index..'/'..#open)
 p.title:SetWidth(many and 178 or 230);p.title.label:SetText(r.link or 'Waiting for item…')
 if r.winner then p.winnerShade:Show()else p.winnerShade:Hide()end
 local list=lines(r)
 local fixed=(r.winner or r.passed)and 1 or 0
 local limit=math.max(0,#list+fixed-4)
 r.offset=math.min(limit,r.offset or 0)
 if limit>0 then
  local track=15*(4-fixed)
  local thumb=math.max(5,track*(4-fixed)/#list)
  p.scroll:SetSize(2,thumb);p.scroll:ClearAllPoints()
  p.scroll:SetPoint('TOPRIGHT',-4,-19-fixed*15-(track-thumb)*r.offset/limit);p.scroll:Show()
 else p.scroll:Hide()end
 for i,b in ipairs(p.rows)do
  local entry=list[i-fixed+r.offset]
  b.pass=false
  if i<=fixed then
   b.label:SetText(describe(r));b:Show()
  elseif entry then
   b.pass=entry[2]==4
   b.label:SetText(entry[1]);b:Show()
  else b:Hide()end
 end
 p:Show()
end
function R.Preview(show)
 if show and not R.preview then R.beforePreview=card and card.roll end
 if not show and R.preview and card then card.roll=R.beforePreview;R.beforePreview=nil end
 R.preview=show or nil;render();return card
end
local function refresh()
 render()
 for i=1,4 do
  local f=_G['GroupLootFrame'..i]
  if f then
   if R.enabled and not f.stormRollHook then
    f:HookScript('OnShow',function(frame)updateFrame(frame);render()end);f.stormRollHook=true
   end
   updateFrame(f)
  end
 end
 if not panel or not panel:IsShown()then return end
 panel.empty:SetText(R.enabled and 'No rolls yet this session.'or 'Enable group rolls in Loot & Progress.')
 if #history==0 then panel.empty:Show()else panel.empty:Hide()end
 for i,row in ipairs(panel.rows)do
  local r=history[i]
  row.roll=r
  if r then
   row.item:SetText(r.link or 'Waiting for item…')
   row.result:SetText(describe(r))
   row.result:SetTextColor(r.winner and .96 or .83,r.winner and .94 or .83,r.winner and .88 or .83)
   if r.winner then row.winnerShade:Show()else row.winnerShade:Hide()end
   row:Show()
  else row:Hide()end
 end
 panel:SetHeight(60+math.max(1,#history)*27)
end
local function receive(text)
 local key=itemKey(text)
 if not key then return end
 for _,f in ipairs(formats)do
  local a,b,c=text:match(f.pattern)
  if a then
   local args={a,b,c}
   local link=args[f.item]
   if itemKey(link)~=key then return end
   local who=args[f.player]or UnitName('player')or 'You'
   who=who:match('|Hplayer:([^:|]+)')or who:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
   local number=tonumber(args[f.number])
   local r
   -- Simultaneous identical drops have no chat roll ID. Use the oldest
   -- compatible open copy; a player's second choice goes to the next copy.
   for i=#history,1,-1 do
    local v=history[i]
    if not v.key and v.id and not v.cancelled then
     v.link=GetLootRollItemLink(v.id);v.key=itemKey(v.link)
    end
    if v.key==key and not v.winner and not v.passed and GetTime()<=v.expires then
     local vote=v.votes[who]
     if f.kind=='won'or f.kind=='passed'or not vote or f.kind=='rolled'and not vote.number then r=v;break end
    end
   end
   if not r then
    if f.kind~='won'and f.kind~='passed'then return end
    -- Some servers send only the compact final result.
    if history[1]and history[1].key==key and history[1].finished and GetTime()-history[1].finished<.5 then return end
    r=newRoll(nil,link)
   end
   if f.choice then
    local previous=r.votes[who]
    if previous then r.counts[previous.choice]=r.counts[previous.choice]-1 end
    r.names=nil
    r.votes[who]={choice=f.choice,number=number,class=playerClass(who)or previous and previous.class}
    if who==UnitName('player')then r.keep=f.choice~=4 end
    r.counts[f.choice]=r.counts[f.choice]+1
   end
   if f.kind=='won'then r.winner=who;r.winnerClass=playerClass(who) elseif f.kind=='passed'then r.passed=true end
   if r.winner or r.passed then
    r.finished=GetTime()
    if r.winner and not M.preview.loot then
     local v=r.votes[r.winner]
     local icon=r.icon or GetItemIcon and GetItemIcon(link)
     M.ShowLoot(colored(r.winner,v,r.winnerClass)..' won '..(link:match('|h%[(.-)%]|h')or 'the roll'),
      icon or M.unknownIcon,v and v.number,.94,.81,.49,nil,nil,nil,nil,r.quality)
    end
   end
   refresh()
   return
  end
 end
end
function R.Event(event,value)
 if event=='START_LOOT_ROLL'then
  if not byID(value)then
   local r=newRoll(value,GetLootRollItemLink(value))
   if card and not R.preview and card.roll and (card.roll.finished or card.roll.cancelled)then card.roll=r end
   refresh()
  end
 elseif event=='CANCEL_LOOT_ROLL'then
  local r=byID(value)
  if r then r.cancelled=true;if not r.keep then r.expires=GetTime()+5 end;refresh()end
 elseif event=='CHAT_MSG_LOOT'and type(value)=='string'then receive(value)
 elseif event=='PLAYER_ENTERING_WORLD'then
  for _,r in ipairs(history)do r.id=nil;r.cancelled=true;r.expires=0 end
  refresh()
 end
end
function R.Apply(enabled)
 if enabled and not formats[1]then prepare()end
 R.enabled=enabled
 M.Register(events,enabled)
 if not enabled then wipe(history);wipe(open);R.preview=nil end
 if enabled and not R.hooked and hooksecurefunc and GameTooltip and GameTooltip.SetLootRollItem then
  hooksecurefunc(GameTooltip,'SetLootRollItem',function(_,id)
   local r=R.enabled and byID(id)
   if r then details(r)end
  end)
  R.hooked=true
 end
 refresh()
end
function R.Toggle()
 if panel and panel:IsShown()then panel:Hide();return end
 if not panel then
  panel=CreateFrame('Frame','StormUIRollHistory',UIParent)
  panel:SetFrameStrata('DIALOG');panel:SetSize(476,110);panel:SetPoint('CENTER')
  panel:SetClampedToScreen(true);panel:SetMovable(true);panel:EnableMouse(true)
  panel:RegisterForDrag('LeftButton');panel:SetScript('OnDragStart',panel.StartMoving);panel:SetScript('OnDragStop',panel.StopMovingOrSizing)
  panelArt(panel)
  dice(panel,18,15,-11)
  CreateFrame('Button',nil,panel,'UIPanelCloseButton'):SetPoint('TOPRIGHT',-3,-3)
  local function text(parent,size,x,y,width,align)
   local s=parent:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
   C.Font(s,size,'OUTLINE');s:SetWidth(width);s:SetWordWrap(false);s:SetJustifyH(align or 'LEFT')
   s:SetPoint('TOPLEFT',x,y);return s
  end
  local title=text(panel,15,38,-13,377)
  title:SetText('Group loot rolls');title:SetTextColor(1,.81,.32)
  panel.empty=text(panel,12,15,-49,440)
  panel.rows={}
  for i=1,12 do
   local row=CreateFrame('Button',nil,panel);panel.rows[i]=row
   row:SetSize(448,26);row:SetPoint('TOPLEFT',14,-40-(i-1)*27)
   row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]])
   row.winnerShade=winnerShade(row)
   row.item=text(row,12,2,-5,222);row.result=text(row,11,229,-6,215,'RIGHT')
   row:SetScript('OnEnter',function(self)
    local r=self.roll
    GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
    if r.link then GameTooltip:SetHyperlink(r.link)end
    GameTooltip:AddLine(describe(r),1,.85,.4);details(r)
   end)
   row:SetScript('OnLeave',function()GameTooltip:Hide()end)
   row:SetScript('OnClick',function(self)if self.roll.link then HandleModifiedItemClick(self.roll.link)end end)
  end
  if UISpecialFrames then table.insert(UISpecialFrames,'StormUIRollHistory')end
 end
 panel:Show();refresh()
end
if SlashCmdList then SLASH_STORMUIROLLS1='/suirolls';SlashCmdList.STORMUIROLLS=R.Toggle end
end
