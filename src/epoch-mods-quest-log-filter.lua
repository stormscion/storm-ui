-- A view-only filter. Native quest indices, actions and data APIs stay intact.
do
local E=EpochModsStormscion;local C,I=E and E.CPA,E and E.Interface
if not C or not I or not C.schemas.interface then return end
local Q={matches={},tokens={},query='',dirty=true};E.QuestSearch=Q
if E.Profiles then E.Profiles.RegisterDefaults('interface',{questLogSearch=true,questLogRecent=true})end
local function enabled()return E.ModuleEnabled('interface')and E.Settings('interface').questLogSearch~=false end
local function highlightsEnabled()return E.ModuleEnabled('interface')and E.Settings('interface').questLogRecent~=false end
local function shown()return QuestLogFrame and QuestLogFrame:IsShown()end
local function supported()
 local s=QuestLogScrollFrame;local b=s and s.buttons and s.buttons[1]
 return b and b.tag and b.groupMates and b.check and b.normalText and QuestLogCount
  and QuestLogScrollFrameScrollBar and type(QuestLog_Update)=='function'
  and QuestLogHighlightFrame and type(HybridScrollFrame_Update)=='function'
  and type(HybridScrollFrame_GetOffset)=='function'and type(QuestLogTitleButton_Resize)=='function'
end
local function setShown(region,value)if value then region:Show()else region:Hide()end end
local yes=E.CPA.IsClientFlag
local function clear(t)for k in pairs(t)do t[k]=nil end end
local RECENT_DURATION=600
local recent={}
local function pruneRecent(now)
 local nextExpiry
 for id,expiry in pairs(recent)do
  if expiry<=now then recent[id]=nil
  elseif not nextExpiry or expiry<nextExpiry then nextExpiry=expiry end
 end
 return nextExpiry
end
local function recentTick()
 if Q.recentExpiry and GetTime()>=Q.recentExpiry then Q.Render()end
end
local function paintRowDetails()
 local brackets=E.ModuleEnabled('interface')
 local oldCompletion=COMPLETE and '('..COMPLETE..')'
 local newCompletion=COMPLETE and '['..COMPLETE..']'
 local from,to=oldCompletion,newCompletion
 if not brackets then from,to=to,from end
 local expiry=highlightsEnabled()and next(recent)and pruneRecent(GetTime())or nil
 for _,row in ipairs(QuestLogScrollFrame.buttons)do
  local active
  if row:IsShown()then
   if from and row.tag:IsShown()and row.tag:GetText()==from then
    row.tag:SetText(to);QuestLogTitleButton_Resize(row)
   end
   if expiry then
    local _,_,_,_,header,_,_,_,id=GetQuestLogTitle(row:GetID())
    active=not yes(header)and recent[id]
   end
  end
  local mark=row.stormRecentQuest
  if active and not mark then
   mark=row:CreateTexture(nil,'BACKGROUND')
   mark:SetPoint('TOPLEFT',row,'TOPLEFT',3,0);mark:SetPoint('BOTTOMRIGHT',row,'BOTTOMRIGHT',-2,0)
   mark:SetTexture([[Interface\Buttons\WHITE8X8]])
   mark:SetGradientAlpha('HORIZONTAL',1,.7,.24,.20,1,.7,.24,.025)
   row.stormRecentQuest=mark
  end
  if mark then if active then mark:Show()else mark:Hide()end end
 end
 local chains=E.QuestChains
 if chains then chains.PaintLogRows(QuestLogScrollFrame.buttons)end
 if (expiry~=nil)~=(Q.recentExpiry~=nil)then Q.driver:SetScript('OnUpdate',expiry and recentTick or nil)end
 Q.recentExpiry=expiry
end
local function questAt(index)
 if type(index)~='number'or index<1 or index>GetNumQuestLogEntries()then return end
 local _,_,_,_,header,_,_,_,id=GetQuestLogTitle(index)
 if not yes(header)and id and id>0 then return id end
end
local function accepted(index,id)
 if type(id)~='number'or id<=0 then id=questAt(index)end
 if not id then Q.pendingRecentIndex=index;return end
 Q.pendingSelection=id
 if highlightsEnabled()then
  local now=GetTime()
  pruneRecent(now)
  recent[id]=now+RECENT_DURATION
 end
end
local function questIndex(id)
 for index=1,GetNumQuestLogEntries()do
  local _,_,_,_,header,_,_,_,questID=GetQuestLogTitle(index)
  if not yes(header)and questID==id then return index end
 end
end
local function abandoningQuest()
 return StaticPopup_Visible and (StaticPopup_Visible('ABANDON_QUEST') or StaticPopup_Visible('ABANDON_QUEST_WITH_ITEMS'))
end
-- FrameXML reparents this footer between the detail and full log windows.
-- Keep its buttons above the recycled list rows without changing strata or
-- overriding the client's eligibility checks and confirmation dialogs.
function Q.SyncFooter()
 local panel,scroll=QuestLogControlPanel,QuestLogScrollFrame
 if not panel or not scroll or not shown()or abandoningQuest()or InCombatLockdown()then return end
 if panel:GetParent()~=QuestLogFrame or not panel:IsShown()then
  if QuestLogControlPanel_UpdatePosition then QuestLogControlPanel_UpdatePosition()end
 end
 if panel:GetParent()~=QuestLogFrame then return end
 local level=math.max(QuestLogFrame:GetFrameLevel()+1,scroll:GetFrameLevel()+1)
 local row=scroll.buttons and scroll.buttons[1]
 if row then level=math.max(level,row:GetFrameLevel()+2)end
 if panel:GetFrameLevel()<level then panel:SetFrameLevel(level)end
 local function place(button)
  if button and button:GetFrameLevel()<=panel:GetFrameLevel()then button:SetFrameLevel(panel:GetFrameLevel()+1)end
 end
 place(QuestLogFrameAbandonButton);place(QuestLogFrameTrackButton);place(QuestLogFramePushQuestButton)
 local selected=GetQuestLogSelection()
 if selected and selected>0 and QuestLogFrameTrackButton and not yes(QuestLogFrameTrackButton:IsEnabled())
  and QuestLogControlPanel_UpdateState then QuestLogControlPanel_UpdateState()end
end
local function revealAccepted(retry)
 local id=Q.pendingSelection
 if not Q.revealAccepted or not id or Q.selectingAccepted or not QuestLog_SetSelection or abandoningQuest()then return end
 if InCombatLockdown and InCombatLockdown()then
  Q.driver:RegisterEvent('PLAYER_REGEN_ENABLED')
  return
 end
 Q.selectingAccepted=true
 local index=questIndex(id)
 if not index and ExpandQuestHeader and CollapseQuestHeader then
  for header=GetNumQuestLogEntries(),1,-1 do
   local _,_,_,_,isHeader,closed=GetQuestLogTitle(header)
   if yes(isHeader)and yes(closed)then
    ExpandQuestHeader(header)
    index=questIndex(id)
    if index then break end
    CollapseQuestHeader(header)
   end
  end
 end
 if index or retry then Q.pendingSelection,Q.revealAccepted=nil,nil end
 if index then
  QuestLog_Update()
  QuestLog_SetSelection(index)
 end
 Q.selectingAccepted=nil
end
local function matches(title,zone)
 for _,token in ipairs(Q.tokens)do
  if not string.find(title,token,1,true)and not string.find(zone,token,1,true)then return false end
 end
 return true
end
function Q.BuildMatches()
 local count=GetNumQuestLogEntries()
 if not Q.dirty and Q.matchCount==count then return count end
 Q.dirty=nil;Q.matchCount=count
 clear(Q.matches)
 local zone,header,added='',nil,nil
 local single
 for index=1,count do
  local title,_,_,_,isHeader=GetQuestLogTitle(index)
  if yes(isHeader)then
   zone,header=string.lower(title or''),index
   if matches(zone,'')then Q.matches[#Q.matches+1]=index;added=index end
  elseif title and matches(string.lower(title),zone)then
   if header and added~=header then Q.matches[#Q.matches+1]=header;added=header end
   Q.matches[#Q.matches+1]=index
   if single==nil then single=index else single=false end
  end
 end
 Q.singleMatch=single or nil
 return count
end
local expandTexture=[[Interface\Buttons\UI-PlusButton-Up]]
local collapseTexture=[[Interface\Buttons\UI-MinusButton-Up]]
local headerGlow=[[Interface\Buttons\UI-PlusButton-Hilight]]
local function rowText(row,index,party)
 local title,level,tag,_,header,collapsed,complete,daily,questID,showID=GetQuestLogTitle(index)
 if not title then return end
 row.isHeader=yes(header)and true or nil
 local color
 if row.isHeader then
  row:SetText(title)
  row:SetNormalTexture(yes(collapsed)and expandTexture or collapseTexture)
  row:SetHighlightTexture(headerGlow)
  row.tag:Hide();row.groupMates:Hide();row.check:Hide()
  color=QuestDifficultyColors and QuestDifficultyColors.header
 else
  if level and ENABLE_COLORBLIND_MODE=='1'then title=('['..level..'] ')..title end
  local prefix=questID and yes(showID)and ('  '..questID..' - ')or '  '
  row:SetText(prefix..title)
  row:SetNormalTexture('');row:SetHighlightTexture('')
  local status=tonumber(complete)or (yes(complete)and 1 or 0)
  if status<0 then tag=FAILED
  elseif status>0 then tag=COMPLETE
  elseif yes(daily)then tag=tag and DAILY_QUEST_TAG_TEMPLATE and DAILY_QUEST_TAG_TEMPLATE:format(tag)or DAILY or tag end
  if tag then row.tag:SetText('('..tag..')')end
  setShown(row.tag,tag)
  local count=0
  if IsUnitOnQuest then
   for member=1,party do
    if yes(IsUnitOnQuest(index,'party'..member))then count=count+1 end
   end
  end
  if count>0 then row.groupMates:SetText('['..count..']')end
  setShown(row.groupMates,count>0)
  setShown(row.check,IsQuestWatched and yes(IsQuestWatched(index)))
  color=GetQuestDifficultyColor(level or 0)
 end
 color=color or HIGHLIGHT_FONT_COLOR
 row.r,row.g,row.b=color.r,color.g,color.b
 if color.font then row:SetNormalFontObject(color.font)end
 row.tag:SetTextColor(row.r,row.g,row.b);row.groupMates:SetTextColor(row.r,row.g,row.b)
 QuestLogTitleButton_Resize(row)
 return true
end
local function paintRows()
 local scroll=QuestLogScrollFrame
 local offset=HybridScrollFrame_GetOffset(scroll)
 local current=GetQuestLogSelection()
 local party=GetNumPartyMembers and GetNumPartyMembers()or 0
 local selected
 for slot,row in ipairs(scroll.buttons)do
  local index=Q.matches[offset+slot]
  row:UnlockHighlight()
  if index and rowText(row,index,party)then
   row:SetID(index);row:Show()
   if index==current then selected=row end
  else
   row:Hide();row:SetID(0);row.isHeader=nil
  end
 end
 local highlight=QuestLogHighlightFrame
 highlight:Hide()
 if not selected then return end
 local readable=HIGHLIGHT_FONT_COLOR
 selected.tag:SetTextColor(readable.r,readable.g,readable.b)
 selected.groupMates:SetTextColor(readable.r,readable.g,readable.b)
 selected:LockHighlight()
 highlight:SetParent(selected);highlight:ClearAllPoints()
 highlight:SetPoint('TOPLEFT',selected,'TOPLEFT');highlight:SetPoint('BOTTOMRIGHT',selected,'BOTTOMRIGHT')
 if QuestLogSkillHighlight then QuestLogSkillHighlight:SetVertexColor(selected.r,selected.g,selected.b)end
 highlight:Show()
end
local function layout()
 local box=Q.box;if not box then return end
 -- The native quest/daily counter keeps its original anchors and width.
 -- Share the header row; constrain search to the remaining right-hand space.
 local width=math.max(40,math.min(150,QuestLogScrollFrame:GetWidth()-QuestLogCount:GetWidth()-77))
 if Q.width~=width then box:SetWidth(width);Q.width=width end
 local font=E.GetUIFontPath and E.GetUIFontPath()
 if font and font~=Q.font then box:SetFont(font,11,'');Q.font=font end
end
function Q.Render(reveal)
 if Q.busy or not shown()or not supported()then return end
 if E.ModuleEnabled('interface')then Q.SyncFooter()end
 if not enabled()then paintRowDetails();return end
 layout();if Q.query==''then paintRowDetails();return end
 Q.busy=true
 Q.BuildMatches();local scroll=QuestLogScrollFrame
 local single=Q.singleMatch
 local questID=single and questAt(single)
 if not abandoningQuest()then
  if questID and questID~=Q.autoSelected and QuestLog_SetSelection and GetQuestLogSelection()~=single then
   QuestLog_SetSelection(single)
  end
  Q.autoSelected=questID
 end
 local height=scroll.buttons[1]:GetHeight()
 -- Update/clamp BEFORE painting: the native scrollbar may synchronously
 -- repaint its rows while it changes range. Our real-index rows come last.
 HybridScrollFrame_Update(scroll,#Q.matches*height,#scroll.buttons*height)
 if reveal then
  local selected=GetQuestLogSelection();local offset=HybridScrollFrame_GetOffset(scroll)
  local visible=math.max(1,math.floor(scroll:GetHeight()/height))
  for row,index in ipairs(Q.matches)do
   if index==selected then
    if row<=offset then QuestLogScrollFrameScrollBar:SetValue((row-1)*height)
    elseif row>offset+visible then QuestLogScrollFrameScrollBar:SetValue((row-visible)*height)end
    break
   end
  end
 end
 paintRows()
 if #Q.matches==0 then Q.empty:Show()else Q.empty:Hide()end
 Q.busy=false
 paintRowDetails()
end
local function searchHeaders(restore)
 if not ExpandQuestHeader or not CollapseQuestHeader then return end
 local selected=GetQuestLogSelection()
 local questID=selected and selected>0 and select(9,GetQuestLogTitle(selected))
 local closed=restore and Q.closed or {}
 if not closed then return end
 Q.busy=true
 for index=GetNumQuestLogEntries(),1,-1 do
  local title,_,_,_,header,collapsed=GetQuestLogTitle(index)
  if yes(header)and title then
   if restore and closed[title]and not yes(collapsed)then CollapseQuestHeader(index)
   elseif not restore and yes(collapsed)then closed[title]=true;ExpandQuestHeader(index)end
  end
 end
 if questID and QuestLog_SetSelection and not abandoningQuest()then
  for index=1,GetNumQuestLogEntries()do
   if select(9,GetQuestLogTitle(index))==questID then
    if GetQuestLogSelection()~=index then QuestLog_SetSelection(index)end
    break
   end
  end
 end
 Q.busy=false;Q.dirty=true;Q.closed=not restore and closed or nil
end
function Q.SetQuery(value)
 value=value or''
 if value==''and Q.box and (Q.box:GetText()or'')~=''then Q.box:SetText('')end
 local normalized=string.lower(value):match('^%s*(.-)%s*$')
 if normalized==Q.query then return end
 local previous=Q.query
 if previous==''and normalized~=''then Q.originalScroll=QuestLogScrollFrameScrollBar:GetValue()end
 Q.query=normalized;Q.dirty=true;Q.autoSelected=nil;clear(Q.tokens)
 for token in string.gmatch(normalized,'%S+')do Q.tokens[#Q.tokens+1]=token end
 if Q.empty then Q.empty:Hide()end
 if not supported()then return end
 if normalized~=''then
  if previous==''then searchHeaders(false)end
  QuestLogScrollFrameScrollBar:SetValue(0);QuestLog_Update();Q.Render()
 else
  searchHeaders(true)
  -- Restore the native range before restoring the pre-search scroll offset.
  QuestLog_Update()
  if Q.originalScroll then
   if shown()then QuestLogScrollFrameScrollBar:SetValue(Q.originalScroll)else Q.restoreScroll=Q.originalScroll end
  end
  Q.originalScroll=nil
  QuestLog_Update()
 end
end
local function makeBox()
 if Q.box then return end
 local box=CreateFrame('EditBox','StormUIQuestSearchBox',QuestLogFrame,'InputBoxTemplate');Q.box=box
 box:SetHeight(20);box:SetPoint('LEFT',QuestLogCount,'RIGHT',10,0)
 box:SetAutoFocus(false);box:SetMaxLetters(120);box:SetTextInsets(6,18,0,0);box:SetJustifyV('MIDDLE')
 local close=CreateFrame('Button',nil,box,'UIPanelCloseButton')
 close:SetWidth(20);close:SetHeight(20);close:SetPoint('RIGHT',box,'RIGHT',2,0)
 E.UISearch.Attach(box,{placeholder='Search quests',clear=close,
  onChange=function(value)if enabled()then Q.SetQuery(value)end end,
  onClear=Q.SetQuery})
 Q.placeholder,Q.clear=box.placeholder,close
 local empty=QuestLogScrollFrame:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');Q.empty=empty
 empty:SetPoint('TOP',QuestLogScrollFrame,'TOP',0,-12);empty:SetText('No matching quests');empty:Hide()
 box:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:AddLine('Search quests')
  GameTooltip:AddLine('Filter quest titles or category names, including collapsed categories. Escape or X clears the filter.',1,1,1,true)
  GameTooltip:Show()
 end)
 box:SetScript('OnLeave',function()GameTooltip:Hide()end)
 -- No OnUpdate, replacement click handlers or rewritten quest data APIs.
end
function Q.ApplySettings()
 Q.dirty=true
 local ready=supported()
 local interfaceEnabled=E.ModuleEnabled('interface')
 if interfaceEnabled then
  Q.driver:RegisterEvent('QUEST_ACCEPTED');Q.driver:RegisterEvent('QUEST_LOG_UPDATE')
 else
  Q.driver:UnregisterEvent('QUEST_ACCEPTED');Q.driver:UnregisterEvent('QUEST_LOG_UPDATE')
  Q.driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
  Q.pendingRecentIndex,Q.pendingSelection,Q.revealAccepted=nil,nil,nil
 end
 if not ready then if Q.box then Q.SetQuery('');Q.box:Hide()end;return end
 if enabled()then makeBox();layout();Q.box:Show()
 elseif Q.box then Q.SetQuery('');Q.box:ClearFocus();Q.box:Hide();Q.empty:Hide()end
 local loader=E.QuestingLoader
 if interfaceEnabled or loader and loader.ChainsEnabled and loader.ChainsEnabled()then
  if not Q.hooked then
   Q.hooked=true
   hooksecurefunc('QuestLog_Update',function()Q.Render()end)
   hooksecurefunc('QuestLog_SetSelection',function()Q.dirty=true;Q.Render(true)end)
   for _,name in ipairs({'ExpandQuestHeader','CollapseQuestHeader'})do
    if type(_G[name])=='function'then hooksecurefunc(name,function()Q.dirty=true end)end
   end
   -- HybridScrollFrame.update can retain the original quest updater rather
   -- than the hooked global. Finish that specific scrollbar path as well.
   if type(HybridScrollFrame_SetOffset)=='function'then
    hooksecurefunc('HybridScrollFrame_SetOffset',function(scroll)if scroll==QuestLogScrollFrame then Q.Render()end end)
   end
   QuestLogFrame:HookScript('OnShow',function()
    if Q.restoreScroll then QuestLogScrollFrameScrollBar:SetValue(Q.restoreScroll);Q.restoreScroll=nil;QuestLog_Update()end
    Q.revealAccepted=Q.pendingSelection~=nil or Q.pendingRecentIndex~=nil
    revealAccepted(false)
    Q.Render()
   end)
   QuestLogFrame:HookScript('OnHide',function()
    Q.revealAccepted=nil;Q.driver:UnregisterEvent('PLAYER_REGEN_ENABLED')
    Q.driver:SetScript('OnUpdate',nil);Q.recentExpiry=nil
    if Q.box then Q.SetQuery('');Q.box:ClearFocus()end
   end)
  end
 end
 Q.Render()
end
local prior=I.ApplySettings
I.ApplySettings=function(...)prior(...);Q.ApplySettings()end
C.schemas.interface.sections[#C.schemas.interface.sections+1]={id='questSearch',title='Quest log',fields={
 {key='questLogSearch',label='Quest-log search',type='toggle',default=true,
  tooltip='Search quest titles and categories without changing quest tracking. Clearing the search restores collapsed categories.'},
 {key='questLogRecent',label='Highlight recently accepted quests',type='toggle',default=true,
  tooltip='Adds a subtle background for ten minutes after you accept a quest.'},
}}
local driver=CreateFrame('Frame');Q.driver=driver
driver:RegisterEvent('PLAYER_LOGIN')
driver:SetScript('OnEvent',function(_,event,index,id)
 if event=='QUEST_ACCEPTED'then
  Q.pendingSelection,Q.pendingRecentIndex,Q.revealAccepted=nil,nil,nil
  accepted(index,id);Q.dirty=true;Q.Render()
 elseif event=='QUEST_LOG_UPDATE'then
  if Q.pendingRecentIndex then
   local pending=Q.pendingRecentIndex;Q.pendingRecentIndex=nil
   local pendingID=questAt(pending)
   if pendingID then accepted(pending,pendingID)end
  end
  revealAccepted(true)
  Q.dirty=true
  if enabled()or highlightsEnabled()then Q.Render()end
 elseif event=='PLAYER_REGEN_ENABLED'then
  Q.driver:UnregisterEvent(event)
  revealAccepted(true)
 else Q.ApplySettings()end
end)
end
