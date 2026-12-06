-- Quest-chain routes are generated offline. The active provider loads only its own index.
do
local E=EpochModsStormscion
local D,M,L=E.QuestData,E.QuestModel,E.QuestingLoader
local C={};E.QuestChains=C
local packs,requested={},{}
local detailPacks,requestedDetails={},{}
local icon=[[Interface\TradeSkillFrame\UI-TradeSkill-LinkButton]]
-- The atlas has the chain at the top and its separate button border below.
local inlineIcon='|T'..icon..':7:14:0:0:32:32:3:24:3:14|t'
local bronze,gold={.96,.56,.38},{1,.87,.41}
local visibleRows=12
local panel,queueQuestRefresh

function D.RegisterChains(provider,routes,quests,breadcrumbs)
 local byQuest={}
 for index,route in ipairs(routes)do
  for step,id in ipairs(route)do
   local entries=byQuest[id]
   if not entries then entries={};byQuest[id]=entries end
   entries[#entries+1]={route=route,index=index,step=step}
  end
 end
 packs[provider]={provider=provider,quests=quests,byQuest=byQuest,breadcrumbs=breadcrumbs}
end
function D.RegisterChainDetails(provider,details)
 detailPacks[provider]=details
 if panel and panel.chain and panel.chain.data.provider==provider then queueQuestRefresh(0)end
end

function C.Available()
 local provider=L.Provider()
 return packs[provider]~=nil or GetAddOnMetadata and GetAddOnMetadata('StormUIQuestData'..provider..'Chains','Version')=='1'
end

local function pack()
 if not L.ChainsEnabled()then return end
 local provider=L.Provider()
 if not packs[provider]and not requested[provider]and not InCombatLockdown()and C.Available()then
  requested[provider]=true
  LoadAddOn('StormUIQuestData'..provider..'Chains')
 end
 return packs[provider]
end

local function observed(id)
 return M.active[id] or M.complete and M.complete[id]or M.inferred[id]
end

local function allowed(pack,id,context)
 local row=pack.quests[id]
 if row[6]then
  for _,other in ipairs(row[6])do if observed(other)then return false end end
 end
 if row[2]==0 and row[3]==0 and row[4]==0 then return true end
 return M.CharacterCanAccept({id=id,races=row[2],classes=row[3],skill=row[4],rank=row[5]},context)
end

-- Completed or active branch members identify the player's route. Where
-- there is no evidence yet, prefer the longest eligible route and label
-- the other choices explicitly.
function C.ForQuest(id,data,context)
 if not id then return end
 data=data or pack()
 local candidates=data and data.byQuest[id]
 if not candidates then return end
 context=context or M.EligibilityContext()
 local alternatives={}
 local best,bestScore
 for _,candidate in ipairs(candidates)do
  local score,eligible=0,true
  for _,member in ipairs(candidate.route)do
   if observed(member)then
    if member~=id then score=score+1 end
   elseif not allowed(data,member,context)then eligible=false;break end
  end
  if eligible then
   alternatives[#alternatives+1]=candidate
   if not best or score>bestScore or score==bestScore and #candidate.route>#best.route then
    best,bestScore=candidate,score
   end
  end
 end
 if not best or #best.route<4 then return end
 return best,data,alternatives
end

local function tier(count)
 if count>=8 then return 'Major quest chain',gold end
 return 'Notable quest chain',bronze
end

local function status(id,selected)
 if M.complete and M.complete[id]or M.inferred[id]then return 'Completed',.51,.86,.52 end
 local active=M.active[id]
 if active and active.failed then return 'Failed',.95,.35,.31 end
 if active and active.done then return 'Ready to turn in',1,.85,.39 end
 if id==selected then return 'Current step',1,.86,.51 end
 if active then return 'In progress',.61,.81,1 end
 return nil,.7,.71,.74
end

local function headings(route,data)
 local label,color=tier(#route.route)
 local root=data.quests[route.route[1]][1]
 return label,color,root
end

local function stepText(data,id,index)
 return ('%d. %s'):format(index,data.quests[id][1])
end

local function chainStepText(data,id,prefix,state)
 local quest=data.quests[id]
 local level=state~='Completed'and (M.QuestLevel(M.active[id])or quest.level)
 return prefix..(level and ('[%d] '):format(level)or '')..quest[1]
end

function C.MarkTitle(title,route)
 return route and title..'  '..inlineIcon or title
end

function C.Append(tooltip,id,route,data,alternates,details,fullLink)
 local label,color,root=headings(route,data)
 local count=#route.route
 if details then tooltip:AddLine(' ');tooltip:AddLine(root,unpack(color))end
 M.AddTooltipRow(tooltip,inlineIcon..' '..label,('Step %d of %d'):format(route.step,count),
  color[1],color[2],color[3],color[1],color[2],color[3])
 if not details then return end
 local first=math.max(1,math.min(route.step-4,count-visibleRows+1))
 local last=math.min(count,first+visibleRows-1)
 if first>1 then tooltip:AddLine(('%d earlier steps'):format(first-1),.62,.66,.72)end
 for index=first,last do
  local member=route.route[index]
  local state,r,g,b=status(member,id)
  local label=stepText(data,member,index)
  if member==id then label='> '..label end
  M.AddTooltipRow(tooltip,label,state,r,g,b,r,g,b)
 end
 if last<count then tooltip:AddLine(('%d later steps'):format(count-last),.62,.66,.72)end
 local hasOptional
 if fullLink then
  for _,member in ipairs(route.route)do
   if data.breadcrumbs[member]then hasOptional=true;break end
  end
 end
 if fullLink and (#alternates>1 or count>visibleRows or hasOptional)then
  tooltip:AddLine('Click the chain icon for the full route',.65,.79,1)
 elseif count>visibleRows then
  tooltip:AddLine('Full route in the quest log',.65,.79,1)
 end
end

local function closePanel()
 if panel then panel:Hide()end
end

local function scrollTo(panel,offset)
 local scroll=panel.scroll
 scroll:SetVerticalScroll(math.max(0,math.min(scroll:GetVerticalScrollRange(),offset)))
end

local function logRewards(kind,count,info)
 local items={}
 local pending
 if not (count and info)then return items end
 for i=1,count()or 0 do
  local name,texture,quantity=info(i)
  local link=GetQuestLogItemLink and GetQuestLogItemLink(kind,i)
  local itemID=link and tonumber(link:match('item:(%d+)'))
  if name or itemID then items[#items+1]={itemID,quantity or 1,name,texture,link}end
  if not itemID and (not name or GetQuestLogItemLink)then pending=true end
 end
 return items,pending
end

local function readLogDetails()
 local story,objective=GetQuestLogQuestText()
 local fixed,fixedPending=logRewards('reward',GetNumQuestLogRewards,GetQuestLogRewardInfo)
 local choices,choicesPending=logRewards('choice',GetNumQuestLogChoices,GetQuestLogChoiceInfo)
 local spell=GetQuestLogRewardSpell and select(2,GetQuestLogRewardSpell())
 local money=GetQuestLogRewardMoney and GetQuestLogRewardMoney()
 local xp=GetQuestLogRewardXP and GetQuestLogRewardXP()
 return {objective,story,fixed,choices,money,spell,xp},fixedPending or choicesPending
end

local function liveDetails(id)
 if not M.active[id] or not (GetQuestLogQuestText and GetQuestLogSelection and SelectQuestLogEntry)then return end
 local selected=GetQuestLogSelection()
 if not selected or selected<1 then return end
 for index=1,GetNumQuestLogEntries()do
  if select(9,GetQuestLogTitle(index))==id then
   if index~=selected then SelectQuestLogEntry(index)end
   local ok,result,pending=pcall(readLogDetails)
   if index~=selected then SelectQuestLogEntry(selected)end
   if ok then return result,pending end
   return
  end
 end
end

local function details(id,data)
 local live,rewardsPending=liveDetails(id)
 if live and ((live[1] and live[1]~='')or (live[2] and live[2]~=''))then return live,rewardsPending end
 local provider=data.provider
 if not detailPacks[provider]and not requestedDetails[provider]and not InCombatLockdown()then
  requestedDetails[provider]=true
  local loaded,reason=LoadAddOn('StormUIQuestData'..provider..'ChainDetails')
  if not loaded then
   requestedDetails[provider]=(reason=='MISSING'or reason=='DISABLED'or reason=='INCOMPATIBLE')and 'unavailable'or nil
  end
 end
 local rows=detailPacks[provider]
 return rows and rows[id]or live,rewardsPending or not rows and requestedDetails[provider]~='unavailable'
end

local function hideItemTip(row)
 row:SetScript('OnUpdate',nil)
 if GameTooltip and GameTooltip:IsOwned(row)then GameTooltip:Hide()end
end

local function paintItem(row)
 local id,quantity,label,texture,link=unpack(row.item,1,5)
 local name,cached,icon
 if id and GetItemInfo then
  local itemName,itemLink,_,_,_,_,_,_,_,itemIcon=GetItemInfo(id)
  name,cached,icon=itemName,itemLink,itemIcon
 end
 row.itemName=name or label or (id and ('Item #%d'):format(id))or'Quest reward'
 row.text:SetText(quantity>1 and ('%s x %d'):format(row.itemName,quantity)or row.itemName)
 row.icon:SetTexture(icon or texture or (id and GetItemIcon and GetItemIcon(id))or[[Interface\Icons\INV_Misc_QuestionMark]])
 return link or cached
end

local function paintItemTip(row,link)
 GameTooltip:ClearLines()
 local loaded=link and pcall(GameTooltip.SetHyperlink,GameTooltip,link)and GameTooltip:NumLines()>0
 if not loaded then
  GameTooltip:ClearLines();GameTooltip:SetText(row.itemName,1,.84,.35)
 end
 GameTooltip:Show()
 return loaded
end

local function enterItem(row)
 if not row.item or not GameTooltip then return end
 GameTooltip:SetOwner(row,'ANCHOR_RIGHT')
 local link=paintItem(row)
 local id=row.item[1]
 if id and not link and GameTooltip.SetHyperlink then pcall(GameTooltip.SetHyperlink,GameTooltip,'item:'..id)end
 if paintItemTip(row,link)or not id then return end
 row.wait,row.retry=0,0
 row:SetScript('OnUpdate',function(self,elapsed)
  self.wait,self.retry=self.wait+elapsed,self.retry+elapsed
  if not GameTooltip:IsOwned(self)or self.wait>4 then self:SetScript('OnUpdate',nil)
  elseif self.retry>=.2 then
   self.retry=0
   local cached=paintItem(self)
   if cached and paintItemTip(self,cached)then self:SetScript('OnUpdate',nil)end
  end
 end)
end

local showChain,showQuest,paintQuest
local ink,heading={.15,.08,.035},{.30,.15,.06}
local stateInk={
 Completed={.08,.28,.10},Failed={.42,.09,.07},
 ['Current step']={.35,.19,.04},['Ready to turn in']={.35,.19,.04},['In progress']={.08,.21,.35},
}

local function layoutPaper(width,height)
 local paper=panel.paper
 if paper:GetWidth()==width and paper:GetHeight()==height then return end
 paper:SetSize(width,height)
 local left,top=width*236/298,height*182/337
 paper.tiles[1]:SetSize(left,top)
 paper.tiles[2]:SetSize(width-left,top)
 paper.tiles[3]:SetSize(left,height-top)
 paper.tiles[4]:SetSize(width-left,height-top)
end

local function layoutPanel()
 local native=QuestLogDetailFrame
 local w,h=native and native:GetWidth()or 350,native and native:GetHeight()or 440
 if w<80 or h<100 then w,h=350,440 end
 local base=QuestLogFrame:GetEffectiveScale()
 local scale=native and native:GetEffectiveScale()or base
 local ratio=base>0 and scale>0 and scale/base or 1
 if panel.anchorScale~=ratio then
  panel.anchorScale=ratio
  panel:SetScale(ratio)
  -- The quest log's visible right border starts 13 pixels below its frame anchor.
  panel:ClearAllPoints()
  panel:SetPoint('TOPLEFT',QuestLogFrame,'TOPRIGHT',3/ratio,-13/ratio)
 end
 panel:SetSize(w,h)
 local width,height=w-44,h-52
 panel.scroll:SetSize(width,height)
 panel.content:SetWidth(width)
end

local function addScrollTrack(scroll,paper)
 local track=CreateFrame('Frame','StormUIQuestChainScrollTrack',panel)
 track:SetFrameLevel(paper:GetFrameLevel());track:EnableMouse(false)
 track:SetPoint('TOPLEFT',scroll,'TOPRIGHT',4,1)
 track:SetPoint('BOTTOMLEFT',scroll,'BOTTOMRIGHT',4,-1)
 track:SetWidth(22);track:Hide()
 local function strip(left,right,top,bottom)
  local texture=track:CreateTexture(nil,'BACKGROUND')
  texture:SetTexture([[Interface\PaperDollInfoFrame\UI-Character-ScrollBar]])
  texture:SetTexCoord(left,right,top,bottom)
  return texture
 end
 local top=strip(0,31/64,0,23/256)
 top:SetPoint('TOPLEFT',track,'TOPLEFT');top:SetPoint('TOPRIGHT',track,'TOPRIGHT');top:SetHeight(20)
 local bottom=strip(33/64,1,82/256,106/256)
 bottom:SetPoint('BOTTOMLEFT',track,'BOTTOMLEFT');bottom:SetPoint('BOTTOMRIGHT',track,'BOTTOMRIGHT');bottom:SetHeight(20)
 local middle=strip(0,31/64,23/256,1)
 middle:SetPoint('TOPLEFT',top,'BOTTOMLEFT');middle:SetPoint('BOTTOMRIGHT',bottom,'TOPRIGHT')
 scroll.haveTrack=true;scroll.scrollBarHideable=true
end

local function stopQuestWait()
 panel.refreshDelay=nil;panel:SetScript('OnUpdate',nil)
 if not panel.waiting then return end
 panel.waiting=nil
 panel:UnregisterEvent('ADDON_LOADED')
 panel:UnregisterEvent('PLAYER_REGEN_ENABLED')
 panel:UnregisterEvent('QUEST_LOG_UPDATE')
end

local function refreshQuest(self,elapsed)
 self.refreshDelay=self.refreshDelay-elapsed
 if self.refreshDelay>0 then return end
 self.refreshDelay=nil;self:SetScript('OnUpdate',nil)
 if self.questID and self:IsVisible()then paintQuest(self.questID,self.scroll:GetVerticalScroll())end
end

queueQuestRefresh=function(delay)
 if not panel or not panel.questID or panel.painting or not panel:IsVisible()then return end
 if panel.refreshDelay and panel.refreshDelay<=delay then return end
 panel.refreshDelay=delay
 panel:SetScript('OnUpdate',refreshQuest)
end

local retryDelays={.15,.45,1,2}
local function waitForQuest()
 if not panel.waiting then
  panel.waiting=true
  panel:RegisterEvent('ADDON_LOADED')
  panel:RegisterEvent('PLAYER_REGEN_ENABLED')
  panel:RegisterEvent('QUEST_LOG_UPDATE')
 end
 local retry=retryDelays[panel.retries+1]
 if retry and not InCombatLockdown()then
  panel.retries=panel.retries+1
  queueQuestRefresh(retry)
 end
end

local function createPanel()
  panel=CreateFrame('Frame','StormUIQuestChainPanel',QuestLogFrame)
  panel:SetFrameStrata('DIALOG');panel:SetClampedToScreen(true);panel:EnableMouse(true)
  panel:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],
   edgeFile=[[Interface\DialogFrame\UI-DialogBox-Border]],edgeSize=22,
   insets={left=8,right=8,top=8,bottom=8}})
  panel:SetBackdropColor(.16,.15,.14,1)
  local header=panel:CreateTexture(nil,'ARTWORK')
  panel.header=header
  header:SetTexture([[Interface\QuestFrame\UI-QuestLogDualPane-Left]])
  header:SetTexCoord(80/512,508/512,36/512,69/512)
  header:SetPoint('TOPLEFT',panel,'TOPLEFT',7,-6)
  header:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-7,-6)
  header:SetHeight(29)
  local title=panel:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
  title:SetJustifyH('LEFT');panel.title=title
  if title.SetWordWrap then title:SetWordWrap(false)end
  local close=CreateFrame('Button',nil,panel,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',panel,'TOPRIGHT',-4,-4)
  close:SetScript('OnClick',closePanel)
  local back=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
  back:SetSize(58,21);back:SetPoint('TOPLEFT',panel,'TOPLEFT',12,-8);back:SetText(BACK or'Back')
  back:SetScript('OnClick',function()showChain(panel.chainScroll)end);panel.back=back;back:Hide()
  local paper=CreateFrame('Frame',nil,panel);paper:SetPoint('TOPLEFT',panel,'TOPLEFT',7,-33)
  paper:SetFrameLevel(panel:GetFrameLevel()+1);paper:EnableMouse(false)
  panel.paper=paper
  local function tile(name,l,r,t,b)
   local texture=paper:CreateTexture(nil,'BACKGROUND')
   texture:SetTexture([[Interface\QuestFrame\UI-QuestDetails-]]..name)
   texture:SetTexCoord(l,r,t,b)
   return texture
  end
  -- The last 19 pixels in the native bottom pieces contain the footer buttons.
  local tl=tile('TopLeft',.078125,1,.2890625,1)
  local tr=tile('TopRight',0,.484375,.2890625,1)
  local bl=tile('BotLeft',.078125,1,0,.60546875)
  local br=tile('BotRight',0,.484375,0,.60546875)
  tl:SetPoint('TOPLEFT',paper,'TOPLEFT')
  tr:SetPoint('TOPLEFT',tl,'TOPRIGHT')
  bl:SetPoint('TOPLEFT',tl,'BOTTOMLEFT')
  br:SetPoint('TOPLEFT',tr,'BOTTOMLEFT')
  paper.tiles={tl,tr,bl,br}
  local scroll=CreateFrame('ScrollFrame','StormUIQuestChainScroll',panel,'UIPanelScrollFrameTemplate')
  scroll:SetFrameLevel(paper:GetFrameLevel()+1)
  -- Give the original-client template a real viewport before setting its child.
  scroll:ClearAllPoints();scroll:SetPoint('TOPLEFT',panel,'TOPLEFT',11,-39)
  addScrollTrack(scroll,paper)
  local content=CreateFrame('Frame',nil,scroll);content:SetHeight(1)
  panel.scroll,panel.content,panel.lines=scroll,content,{}
  layoutPanel()
  scroll:SetScrollChild(content)
  local function wheel(_,delta) scrollTo(panel,scroll:GetVerticalScroll()-delta*32)end
  scroll:EnableMouse(true)
  scroll:EnableMouseWheel(true);scroll:SetScript('OnMouseWheel',wheel)
  panel:EnableMouseWheel(true);panel:SetScript('OnMouseWheel',wheel)
  panel:SetScript('OnHide',function(self)
   stopQuestWait()
   for _,row in ipairs(self.lines)do hideItemTip(row)end
   self.chain,self.chainScroll,self.questID=nil,nil,nil
  end)
  panel:SetScript('OnEvent',function(self,event,addon)
   if not self.questID then return end
   if event=='QUEST_LOG_UPDATE'and not M.active[self.questID]then return end
   local prefix='StormUIQuestData'..self.chain.data.provider
   if event~='ADDON_LOADED'or (addon and addon:sub(1,#prefix)==prefix)then queueQuestRefresh(0)end
  end)
  QuestLogFrame:HookScript('OnHide',closePanel)
end

local function resetRows(title,color,reading)
 layoutPanel()
 panel.title:ClearAllPoints()
 local titleInset=reading and 80 or 18
 panel.title:SetPoint('TOPLEFT',panel,'TOPLEFT',titleInset,-13)
 panel.title:SetWidth(panel:GetWidth()-titleInset-30)
 panel.title:SetText(title);panel.title:SetTextColor(unpack(color))
 if reading then panel.back:Show()else panel.back:Hide()end
 panel.lineCount,panel.rowsHeight=0,4
end

local function addRow(text,color,spacing,font,questID,item,state)
 local index=panel.lineCount+1
 panel.lineCount=index
 local row=panel.lines[index]
 if not row then
  row=CreateFrame('Button',nil,panel.content);panel.lines[index]=row
  row:SetHighlightTexture([[Interface\QuestFrame\UI-QuestLogTitleHighlight]],'ADD')
  row.text=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');row.text:SetJustifyH('LEFT')
  row.icon=row:CreateTexture(nil,'ARTWORK');row.icon:SetSize(22,22);row.icon:SetPoint('TOPLEFT',row,'TOPLEFT',2,-1)
  row:SetScript('OnClick',function(self)if self.questID then showQuest(self.questID)end end)
  row:SetScript('OnEnter',enterItem);row:SetScript('OnLeave',hideItemTip);row:SetScript('OnHide',hideItemTip)
 end
 hideItemTip(row)
 row.questID,row.item=questID,item
 row:EnableMouse(not not (questID or item))
 local inset=7
 local width=panel.scroll:GetWidth()-inset-7
 local left=item and 29 or 0
 row.text:ClearAllPoints();row.text:SetPoint('TOPLEFT',row,'TOPLEFT',left,0)
 if row.text.SetFontObject then row.text:SetFontObject(_G[font or 'QuestFont'])end
 local path,size=row.text:GetFont()
 if path and size then row.text:SetFont(path,size,'')end
 row.text:SetShadowColor(0,0,0,0);row.text:SetShadowOffset(0,0)
 local right=0
 if state then
  if not row.status then
   local label=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
   label:SetPoint('TOPRIGHT',row,'TOPRIGHT')
   label:SetJustifyH('RIGHT')
   label:SetShadowColor(0,0,0,0);label:SetShadowOffset(0,0)
   if label.SetWordWrap then label:SetWordWrap(false)end
   row.status=label
  end
  if path and size then row.status:SetFont(path,size,'')end
  row.status:SetText(state);row.status:SetTextColor(unpack(color))
  right=math.ceil(row.status:GetStringWidth())+10
  row.status:Show()
 elseif row.status then row.status:Hide()end
 row.text:SetWidth(math.max(1,width-left-right))
 -- Rows are reused for the quest description, where wrapping is necessary.
 if row.text.SetWordWrap then row.text:SetWordWrap(not questID)end
 row.text:SetHeight(questID and ((size or 12)+2)or 0)
 if item then paintItem(row);row.icon:Show()else row.text:SetText(text);row.icon:Hide()end
 row.text:SetTextColor(unpack(color))
 local y=panel.rowsHeight+(spacing or 0)
 local textHeight=questID and row.text:GetHeight()or row.text:GetStringHeight()
 local height=math.max(item and 25 or 16,textHeight+4)
 row:ClearAllPoints();row:SetPoint('TOPLEFT',panel.content,'TOPLEFT',inset,-y)
 row:SetSize(width,height);row:Show()
 panel.rowsHeight=y+height
end

local function finishRows(offset)
 for index=panel.lineCount+1,#panel.lines do
  local row=panel.lines[index]
  hideItemTip(row);row:Hide();row.questID,row.item=nil,nil
 end
 panel.content:SetHeight(math.max(1,panel.rowsHeight+6))
 local scroll=panel.scroll
 panel:Show();scroll:UpdateScrollChildRect()
 local range=scroll:GetVerticalScrollRange()
 ScrollFrame_OnScrollRangeChanged(scroll,nil,range)
 -- Let the parchment reach the frame edge when there is no scrollbar.
 local paperWidth=range>0 and scroll:GetWidth()+8 or panel:GetWidth()-14
 layoutPaper(paperWidth,scroll:GetHeight()+12)
 scrollTo(panel,offset or 0)
end

showChain=function(offset)
 local chain=panel.chain
 if not chain then return end
 stopQuestWait()
 panel.questID=nil
 local id,route,data,alternates=chain.id,chain.route,chain.data,chain.alternates
 local _,color,root=headings(route,data)
 resetRows(root,color)
 local context=M.EligibilityContext()
 local function addRoute(entry,alternate)
  local routeLabel=tier(#entry.route)
  if alternate then
   routeLabel='Alternate route: '..data.quests[entry.route[#entry.route]][1]
  end
  addRow(routeLabel,heading,alternate and 8 or 0,'QuestTitleFont')
  for index,member in ipairs(entry.route)do
   for _,optional in ipairs(data.breadcrumbs[member]or {})do
    if allowed(data,optional,context)then
     local state=status(optional,id)
     addRow(chainStepText(data,optional,'Optional: ',state),stateInk[state]or heading,nil,nil,optional,nil,state)
    end
   end
   local state=status(member,id)
   local label=chainStepText(data,member,('%d. '):format(index),state)
   addRow(label,stateInk[state]or ink,nil,nil,member,nil,state)
  end
 end
 addRoute(route)
 for _,candidate in ipairs(alternates)do if candidate~=route then addRoute(candidate,true)end end
 finishRows(offset)
end

paintQuest=function(id,offset)
 local chain=panel.chain
 panel.painting=true
 resetRows(chain.data.quests[id][1],gold,true)
 local info,pending=details(id,chain.data)
 local objective,story,fixed,choices,money,spell,xp
 if info then objective,story,fixed,choices,money,spell,xp=unpack(info,1,7)end
 if not objective or objective==''then objective=D.OfferText(id)end
 local function section(label,spacing)addRow(label,heading,spacing,'QuestTitleFont')end
 local function body(text,spacing)addRow(text,ink,spacing,'QuestFont')end
 local function itemRow(item)addRow(nil,ink,nil,'QuestFont',nil,item)end
 local state=status(id,chain.id)
 if state then addRow(state,stateInk[state]or ink,nil,'QuestFont')end
 local active=M.active[id]
 if (objective and objective~='')or (active and #active.lines>0)then
  section(QUEST_OBJECTIVES or'Objectives',4)
  if objective and objective~=''then body(M.QuestText(objective))end
  if active then for _,line in ipairs(active.lines)do body(line.text)end end
 end
 local quest=D.Quest(id)
 if quest and quest.refs then
  local seen={}
  for _,ref in ipairs(quest.refs)do
   if ref.role=='A'and ref.kind=='I'and ref.id and not seen[ref.id]then
    if not next(seen)then section('Objective items',5)end
    seen[ref.id]=true
    itemRow({ref.id,math.max(1,ref.count or 0),ref.name~=''and ref.name or nil})
   end
  end
 end
 if story and story~=''then section(QUEST_DESCRIPTION or'Description',7);body(M.QuestText(story))end
 if type(spell)=='number'then spell=spell>0 and GetSpellInfo and GetSpellInfo(spell)end
 if (fixed and #fixed>0)or (choices and #choices>0)or (money and money>0)or (xp and xp>0)or spell then
  section(QUEST_REWARDS or'Rewards',7)
  if fixed then for _,item in ipairs(fixed)do itemRow(item)end end
  if money and money>0 then body(GetCoinTextureString and GetCoinTextureString(money)or money..' copper')end
  if xp and xp>0 then body(('%d XP'):format(xp))end
  if spell then body(spell)end
  if choices and #choices>0 then
   body('Choose one',4)
   for _,item in ipairs(choices)do itemRow(item)end
  end
 end
 if panel.lineCount==(state and 1 or 0)then
  local loading=pending and (InCombatLockdown()or panel.retries<#retryDelays)
  body(loading and 'Loading quest details...'or'Quest details are unavailable.')
 end
 finishRows(offset)
 panel.painting=nil
 if pending then waitForQuest()else stopQuestWait()end
end

showQuest=function(id)
 local chain=panel.chain
 if not chain or not chain.data.quests[id]then return end
 stopQuestWait()
 panel.chainScroll=panel.scroll:GetVerticalScroll()
 panel.questID,panel.retries=id,0
 paintQuest(id)
end

local function openPanel(id,route,data,alternates)
 if not panel then createPanel()end
 panel.chain={id=id,route=route,data=data,alternates=alternates}
 showChain()
end

local function ownedTip(badge)
 return GameTooltip and GameTooltip:IsOwned(badge)
end

local function leave(badge)
 if ownedTip(badge)then GameTooltip:Hide()end
end

local function enter(badge)
 local id=badge.questID
 local route,data,alternates=C.ForQuest(id)
 if not route or not GameTooltip then return end
 GameTooltip:SetOwner(badge,'ANCHOR_RIGHT')
 C.Append(GameTooltip,id,route,data,alternates,true,true)
 GameTooltip:Show()
end

local function makeBadge(row)
 local badge=CreateFrame('Button',nil,row)
 badge:SetSize(14,12);badge:SetFrameLevel(row:GetFrameLevel()+1)
 local texture=badge:CreateTexture(nil,'ARTWORK')
 texture:SetSize(14,7);texture:SetPoint('CENTER',badge,'CENTER')
 texture:SetTexture(icon);texture:SetTexCoord(3/32,24/32,3/32,14/32)
 badge.icon=texture
 badge:SetScript('OnEnter',enter);badge:SetScript('OnLeave',leave);badge:SetScript('OnHide',leave)
 badge:SetScript('OnClick',function(self)
  local route,data,alternates=C.ForQuest(self.questID)
  if route then leave(self);openPanel(self.questID,route,data,alternates)end
 end)
 row.stormQuestChain=badge
 return badge
end

function C.PaintLogRows(rows)
 local data=pack()
 local context=data and M.EligibilityContext()
 if not data or panel and panel.chain and panel.chain.data~=data then closePanel()end
 for _,row in ipairs(rows)do
  local id,route
  if data and row:IsShown()then
   local _,_,_,_,header,_,_,_,questID=GetQuestLogTitle(row:GetID())
   if not header or header==0 then id=questID;route=C.ForQuest(id,data,context)end
  end
  local badge=row.stormQuestChain
  if route then
   badge=badge or makeBadge(row)
   if badge.questID~=id then leave(badge);badge.questID=id end
   local major=#route.route>=8
   if badge.major~=major then
    if major then badge.icon:SetVertexColor(1,1,1)
    else badge.icon:SetVertexColor(1,.46,.36)end
    badge.major=major
   end
   badge:ClearAllPoints()
   local text=row.normalText
   local occupied=3+(row.check:IsShown()and row.check:GetWidth()+2 or 0)
   local rowLeft,textLeft=row:GetLeft(),text:GetLeft()
   local right=rowLeft and rowLeft+row:GetWidth()-(row.tag:IsShown()and row.tag:GetWidth()+4 or 0)
   local usable=right and textLeft and right-textLeft-occupied-badge:GetWidth()
   if usable and usable>0 then
    local width=math.min(text:GetStringWidth(),usable)
    if text:GetWidth()~=width then text:SetWidth(width)end
    badge:SetPoint('LEFT',text,'RIGHT',occupied,0)
    badge:Show()
   else badge:Hide()end
  elseif badge then
   if badge:IsShown()and row:IsShown()then QuestLogTitleButton_Resize(row)end
   badge:Hide();badge.questID=nil
  end
 end
end
end
