do
local E=EpochModsStormscion
local D=E.QuestData
local M={active={},order={},units={},items={},bagItems={},itemGoals={},objects={},badges={},zoneBadges={},namedBadges={},inferred={},componentStock={},complete=nil}
E.QuestModel=M
local function truth(value)return value==true or value==1 end
local function greenRange(level)
 return GetQuestGreenRange and GetQuestGreenRange()or math.max(5,math.floor(level/10)+4)
end
local function parse(line)
 if E.QuestObjectiveProgress then return E.QuestObjectiveProgress.Parse(line)end
 local name,current,total=line:match('^%s*(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$')
 return name or line,tonumber(current),tonumber(total)
end
local function capture(expanded,itemTooltips)
 local active,order={},{}
 local entries,total=GetNumQuestLogEntries()
 local collapsed
 for index=1,entries do
  local title,level,tag,_,header,closed,complete,daily,id=GetQuestLogTitle(index)
  if header then
   if truth(closed)then collapsed=true end
  elseif id and id>0 then
   local category=type(tag)=='string'and tag~=''and (tag=='PVP'and 'PvP'or tag)or nil
   local record={id=id,title=title,logLevel=level,logCategory=category,logDaily=truth(daily),
    done=truth(complete),failed=complete==-1,watched=IsQuestWatched and truth(IsQuestWatched(index)),lines={}}
   if itemTooltips and GetQuestLogSpecialItemInfo then
    local link=GetQuestLogSpecialItemInfo(index)
    record.specialItem=link and tonumber(link:match('item:(%d+)'))
   end
   for slot=1,GetNumQuestLeaderBoards(index)or 0 do
    local text,kind,done=GetQuestLogLeaderBoard(slot,index)
    if text then
     local name,current,count=parse(text)
     record.lines[#record.lines+1]={name=name,kind=kind,done=truth(done),current=current,count=count,text=text}
    end
   end
   active[id]=record;order[#order+1]=id
  end
 end
 if collapsed and not expanded and #order<(total or #order)then return active,order,total end
 return active,order
end
local function expandSnapshot(itemTooltips)
 local closed={}
 local selection=GetQuestLogSelection and GetQuestLogSelection()
 local selected=selection and selection>0 and select(9,GetQuestLogTitle(selection))
 for index=GetNumQuestLogEntries(),1,-1 do
  local name,_,_,_,header,collapsed=GetQuestLogTitle(index)
  if name and header and truth(collapsed)then closed[name]=true;ExpandQuestHeader(index)end
 end
 local active,order=capture(true,itemTooltips)
 for index=GetNumQuestLogEntries(),1,-1 do
  local name,_,_,_,header=GetQuestLogTitle(index)
  if header and closed[name]then CollapseQuestHeader(index)end
 end
 if selected and GetQuestLogSelection()~=selection and SelectQuestLogEntry then
  for index=1,GetNumQuestLogEntries()do
   if select(9,GetQuestLogTitle(index))==selected then SelectQuestLogEntry(index);break end
  end
 end
 return active,order
end
local function append(index,key,row)
 local rows=index[key]
 if not rows then rows={};index[key]=rows end
 rows[#rows+1]=row
end
local nativeKinds={U='monster',I='item',O='object',R='object',T='event'}
local symbols={U='kill',I='collect',O='interact',R='interact',T='explore'}
local badgePriority={observe=1,talk=2,kill=3,interact=4,collect=5,turnin=6}
local objectiveLabels={kill='Kill',observe='Spot',talk='Speak with',collect='Collect',interact='Interact',explore='Explore'}
local progressGray,progressYellow,progressGreen={.60,.60,.60},{1,1,0},{.30,.92,.37}
M.targetColor={1,.83,.49}
local professionSpells={[129]=3273,[164]=2018,[165]=2108,[171]=2259,[182]=2366,[185]=2550,
 [186]=2575,[197]=3908,[202]=4036,[333]=7411,[356]=7620,[393]=8613,[755]=25229,[773]=45357}
local function requiredProfession(quest)
 local spell=professionSpells[quest.skill]
 return spell and GetSpellInfo and GetSpellInfo(spell)
end
function M.CompletionColor(fraction)
 local amount=math.max(0,math.min(1,fraction))*2
 local from,to=progressGray,progressYellow
 if amount>1 then from,to,amount=progressYellow,progressGreen,amount-1 end
 return from[1]+(to[1]-from[1])*amount,from[2]+(to[2]-from[2])*amount,from[3]+(to[3]-from[3])*amount
end
function M.ProgressColor(progress)
 local current,required=progress:match('^(%d+)/(%d+)')
 current,required=tonumber(current),tonumber(required)
 if not required or required==0 then return .85,.93,1 end
 return M.CompletionColor(current/required)
end
function M.CompletionText(fraction)
 return ('%d%%'):format(math.floor(fraction*100+.5))
end
function M.TooltipColor(text,r,g,b)
 return ('|cff%02x%02x%02x%s|r'):format(math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5),text)
end
local function targetName(name)
 return M.TooltipColor(name,unpack(M.targetColor))
end
function M.AddTooltipRow(tooltip,label,value,r,g,b,lr,lg,lb,inline)
 lr,lg,lb=lr or .92,lg or .93,lb or .95
 if not value then tooltip:AddLine(label,lr,lg,lb,true)
 elseif tooltip.stormQuestColumns and not inline then tooltip:AddDoubleLine(label,value,lr,lg,lb,r,g,b)
 else tooltip:AddLine(label..'  '..M.TooltipColor(value,r,g,b),lr,lg,lb,true)end
end
local function completion(quest)
 if quest.done then return 1 end
 local sum,count=0,0
 for _,line in ipairs(quest.lines)do
  count=count+1
  if line.current and line.count and line.count>0 then
   sum=sum+(line.done and 1 or math.min(1,line.current/line.count))
  elseif line.done then sum=sum+1 end
 end
 if count==0 then return end
 return sum/count
end
function M.AppendObjectiveProgress(tooltip,quest)
 local shown=0
 for _,detail in ipairs(quest.preparation or {})do
  M.AppendObjective(tooltip,detail,nil,true)
  shown=shown+1
  if shown==4 then return end
 end
 for _,line in ipairs(quest.lines or {})do
  local label=line.name~=''and line.name or quest.objectiveNames and quest.objectiveNames[line]
  if line.current and line.count and line.count>0 then
   local progress=line.current..'/'..line.count
   local r,g,b=M.ProgressColor(progress)
   M.AddTooltipRow(tooltip,label or 'Objective',progress,r,g,b,nil,nil,nil,line.name=='')
   shown=shown+1
  elseif label and not line.done then
   M.AddTooltipRow(tooltip,label)
   shown=shown+1
  end
  if shown==4 then return end
 end
end
function M.QuestLevel(quest)
 if not quest then return end
 if quest.logLevel and quest.logLevel>0 then return quest.logLevel end
 local data=quest.data or quest
 local level=data.recommended and data.recommended>0 and data.recommended or data.level
 return level and level>0 and level or nil
end
local shortInstances={
 ['Stormwind Stockade']='Stockades',
 ['Stormwind Stockades']='Stockades',
 ['Culling of Stratholme']='Culling',
 ['Trial of the Champion']="Champion's Trial",
}
local function instanceTag(name,category)
 local short=(name:match('^.-: (.+)$')or name):gsub('^The ','')
 short=shortInstances[short]or short
 if category=='Heroic'then return short..' (H)'end
 local size=category and category:match('^Raid %((%d+)%)$')
 return size and (short..' ('..size..')')or short
end
local function eliteCategory(category)
 return category=='Elite'or category=='Group'
end
function M.TitleWithLevel(quest,completed)
 local title=quest.title or ''
 local data=quest.data or quest
 local category=data.category
 local active=quest.id and M.active[quest.id]
 local elite=eliteCategory(category)or eliteCategory(quest.logCategory)or active and eliteCategory(active.logCategory)
 if E.QuestingLoader.IsCommission(data.title,D.provider)then category='Commission'
 elseif (data.skill or 0)>0 and (not category or category=='Group')then category='Profession'
 elseif not category or category=='Group'then category=quest.logCategory or category end
 if not category and quest.logDaily then category='Daily'end
 if data.dungeon then category=instanceTag(data.dungeon,category)
 elseif eliteCategory(category)then category=nil end
 if category then title='['..category..'] '..title end
 if elite then title='[Elite] '..title end
 local level=M.QuestLevel(quest)
 if level then title=('[%d] %s'):format(level,title)end
 return completed and '[Completed] '..title or title
end
function M.TitleColor(quest)
 local level=M.QuestLevel(quest)
 local color=level and GetQuestDifficultyColor and GetQuestDifficultyColor(level)
 if color then return color.r,color.g,color.b end
 return 1,.82,.26
end
function M.QuestText(text)
 return (text:gsub('%$[nN]',function()return UnitName and UnitName('player')or 'adventurer'end)
  :gsub('%$[rR]',function()return UnitRace('player')or 'adventurer'end)
  :gsub('%$[cC]',function()return UnitClass('player')or 'adventurer'end))
end
local function questSummary(quest)
 local summary=D.OfferText(quest.id)
 if summary and summary~=''then return M.QuestText(summary)end
end
function M.RestoreTooltipFonts(tip)
 local scaled=tip.stormQuestFonts
 if not scaled then return end
 for line,font in pairs(scaled)do
  line:SetFont(unpack(font))
  scaled[line]=nil
 end
end
local function scaleLastTooltipLine(tip,factor)
 local name=tip:GetName()
 local line=name and _G[name..'TextLeft'..tip:NumLines()]
 if not line then return end
 local path,height,flags=line:GetFont()
 if not height or not path then return end
 local scaled=tip.stormQuestFonts
 if not scaled then
  scaled={};tip.stormQuestFonts=scaled
  tip:HookScript('OnTooltipCleared',M.RestoreTooltipFonts)
  tip:HookScript('OnHide',M.RestoreTooltipFonts)
 end
 if not scaled[line]then scaled[line]={path,height,flags}end
 line:SetFont(path,math.max(4,math.floor(height*factor+.5)),flags)
end
function M.AppendSummary(tip,quest)
 local summary=questSummary(quest)
 if not summary then return end
 tip:AddLine(' ');scaleLastTooltipLine(tip,.4)
 tip:AddLine(summary,.76,.79,.84,true);scaleLastTooltipLine(tip,.88)
end
function M.AppendOffer(tooltip,quest,source,description,state)
 if quest.level and quest.level>0 then
  local color=GetQuestDifficultyColor and GetQuestDifficultyColor(quest.level)
  local required='Requires level '..M.TooltipColor(quest.level,color and color.r or 1,color and color.g or .82,color and color.b or .26)
  tooltip:AddLine(state=='upcoming'and 'Available soon · '..required or required,.82,.84,.88,true)
 elseif state=='upcoming'then
  tooltip:AddLine('Available soon',.82,.84,.88,true)
 end
 local skill=requiredProfession(quest)
 if skill then
  tooltip:AddLine('Requires '..skill..(quest.rank>0 and ' '..quest.rank or ''),.82,.84,.88,true)
 end
 if source and source.name and source.name~=''then
  local giver=source.kind=='U'
  tooltip:AddLine((giver and 'Giver: 'or 'Interact with  ')..targetName(source.name),.85,.93,1,not giver)
 end
 for _,ref in ipairs(quest.refs or {})do
  if ref.role=='F'and ref.name and ref.name~=''and (not source or ref.id~=source.id or ref.kind~=source.kind)then
   tooltip:AddLine((ref.kind=='O'and 'Turn in at 'or 'Turn in to ')..targetName(ref.name),.85,.93,1,true);break
  end
 end
 if description then M.AppendSummary(tooltip,quest)end
end
function M.DropChance(rate)
 if not rate or rate<=0 or rate>=100 then return end
 local rounded=math.floor(rate+.5)
 return rounded==0 and '<1%'or rounded..'%'
end
function M.Symbol(detail)
 if detail.style=='handoff'then return 'turnin' end
 if detail.style~='objective'then return detail.style end
 if detail.observation then return 'observe' end
 if detail.dialogue then return 'talk' end
 return symbols[detail.ref.kind]or'interact'
end
local function setBadge(index,id,symbol)
 if not index[id]or badgePriority[symbol]>badgePriority[index[id]]then index[id]=symbol end
end
local function addNamedBadge(entries,name,id,symbol)
 if not name or name==''then return end
 local old=entries[name]
 if old==false then return end
 if old and old.id~=id then entries[name]=false
 elseif not old or badgePriority[symbol]>badgePriority[old.symbol]then entries[name]={id=id,symbol=symbol}end
end
local function indexBadgeNames(maps,names,detail,symbol)
 local ref=detail.ref
 if ref.kind=='U'then addNamedBadge(names,ref.name,ref.id,symbol)
 else
  local sources=D.Sources(ref)
  if not sources then return end
  for _,source in ipairs(sources)do
   if source.kind=='U'then addNamedBadge(names,source.name,source.id,symbol)end
  end
 end
 for map,sourceID in ref.points:gmatch('([^,@;]+)@?(%d*),[%d,]+')do
  local source=ref.kind=='U'and ref or D.Source(ref,tonumber(sourceID))
  if source and source.kind=='U'and source.name~=''then
   local entries=maps[map]
   if not entries then entries={};maps[map]=entries end
   addNamedBadge(entries,source.name,source.id,symbol)
  end
 end
end
local function indexObjects(objects,detail)
 local ref=detail.ref
 if ref.kind~='O'and ref.kind~='I'and ref.kind~='R'then return end
 if ref.kind~='O'and (not ref.packedSources or not ref.packedSources:find('O,',1,true))then return end
 for token,index in ref.points:gmatch('([^,@;]+)@?(%d*),[%d,]+')do
  local source=ref.kind=='O'and ref or D.Source(ref,tonumber(index))
  if source and source.kind=='O'and source.name~=''then
   local zone=objects[token]
   if not zone then zone={};objects[token]=zone end
   local name=source.name:lower()
   local rows=zone[name]
   if not rows or rows[#rows]~=detail then append(zone,name,detail)end
  end
 end
end
function M.NPCId(guid)
 return guid and (guid:find('^0xF13')or guid:find('^0xF15'))and tonumber(guid:sub(7,12),16)
end
local function objectiveName(ref)
 if ref.name and ref.name~=''then return ref.name end
 if (ref.kind=='I'or ref.kind=='R')and GetItemInfo then return GetItemInfo(ref.id)end
end
function M.Description(detail)
 local ref,line=detail.ref,detail.line
 if detail.style=='turnin'or detail.style=='trackedTurnIn'then return 'Ready to turn in',ref and objectiveName(ref)end
 if detail.style=='pending' then return 'Incomplete',ref and objectiveName(ref)end
 if detail.style=='handoff' then return ref.kind=='O'and 'Interact with'or 'Speak with',objectiveName(ref)end
 if detail.style=='start' then return 'Available quest',ref and objectiveName(ref)end
 local name=detail.observation or detail.dialogue or (ref.objectiveText and line and line.name~=''and line.name)or objectiveName(ref)or(line and line.name)
 local progress=line and line.current and line.count and (line.current..'/'..line.count)
 if not progress and detail.style=='objective' and ref.kind=='I'and ref.count>0 and GetItemCount then
  progress=math.min(ref.count,GetItemCount(ref.id)or 0)..'/'..ref.count
 end
 return name and name~=''and name or objectiveLabels[M.Symbol(detail)],progress
end
function M.AppendObjective(tooltip,detail,chance,inline)
 local label,value=M.Description(detail)
 if detail.style=='pending'or detail.style=='turnin'or detail.style=='trackedTurnIn'then
  tooltip:AddLine(label,.80,.82,.85,true)
  if value then tooltip:AddLine((detail.ref.kind=='O'and 'Turn in at 'or 'Turn in to ')..targetName(value),.85,.93,1,true)end
 elseif detail.style=='handoff'then
  tooltip:AddLine(value and (label..' '..targetName(value))or label,.85,.93,1,true)
 else
  if not value and not chance and detail.line and not detail.dialogue then label=detail.line.text end
  local r,g,b=.48,.83,1
  if value then r,g,b=M.ProgressColor(value)end
  if chance then
   local chanceText='('..chance..')'
   value=value and (value..' '..M.TooltipColor(chanceText,.48,.83,1))or chanceText
  end
  local kind=detail.ref.kind
  if kind=='U'or kind=='O'or kind=='T'then
   local lr,lg,lb=unpack(M.targetColor)
   M.AddTooltipRow(tooltip,label,value,r,g,b,lr,lg,lb,inline)
  else M.AddTooltipRow(tooltip,label,value,r,g,b,nil,nil,nil,inline)end
 end
end
local function objectiveLabel(value)
 if not value then return end
 local label=value:lower():gsub('%s+',' '):match('^%s*(.-)[%.%s]*$')
 return label~=''and label or nil
end
local observationVerbs={spot=true,locate=true,observe=true,scout=true,sight=true,find=true,identify=true,discover=true}
local observationResults={spotted=true,located=true,observed=true,scouted=true,sighted=true,seen=true,found=true,identified=true,discovered=true}
local function observationText(value,target)
 local label=target and objectiveLabel(value)
 if not label then return end
 local verb,name=label:match('^(%a+) (.+)$')
 if name==target and observationVerbs[verb]then return value end
 name,verb=label:match('^(.+) (%a+)$')
 if name==target and observationResults[verb]then return value end
end
local dialoguePrefixes={'speak with ','speak to ','spoken with ','spoken to ','spoke with ','spoke to ',
 'talk to ','talk with ','talked to ','talked with ','listen to ','listened to ','hear ','heard ','interact with '}
local dialogueSuffixes={' spoken to',' spoken with',' talked to',' talked with',' listened to',"'s story heard", ' story heard'}
local function dialogueText(value,target)
 local label=objectiveLabel(value)
 if not label then return end
 label=label:gsub('’',"'")
 for _,prefix in ipairs(dialoguePrefixes)do
  if label:sub(1,#prefix)==prefix then
   local person=label:sub(#prefix+1)
   local tail=target and person:sub(#target+1)
   if not target or person:sub(1,#target)==target and (tail==''or tail:match("^'s ")or tail:match('^ in ')or
    tail:match('^ at ')or tail:match('^ about '))then return value end
  end
 end
 if target then
  for _,suffix in ipairs(dialogueSuffixes)do
   if label==target..suffix then return value end
  end
 end
end
local function soleObjective(row,ref)
 for _,other in ipairs(row.data.refs)do
  if other.role=='A'and other~=ref then return false end
 end
 return true
end
local function dialogueObjective(row,ref,line)
 local target=objectiveLabel(ref.name)
 local recorded=dialogueText(ref.objectiveText)
 local named=target and dialogueText(line and line.name,target)
 if named then return named,line end
 if #row.lines==1 and soleObjective(row,ref)then
  local only=row.lines[1]
  local text=objectiveLabel(only.name)or ''
  if text:match('^kill ')or text:match(' slain$')or text:match(' killed$')or text:match(' destroyed$')then return nil,line end
  local prompt=dialogueText(only.name)or recorded
  if prompt then return prompt,line or only end
 end
 return recorded,line
end
local function labeledObjective(row,ref)
 local label=objectiveLabel(ref.objectiveText)
 if not label then return end
 -- Two objectives with identical log text cannot safely share a done flag.
 for _,peer in ipairs(row.data.refs)do
  if peer~=ref and peer.role=='A'and objectiveLabel(peer.objectiveText)==label then return end
 end
 local match
 for _,line in ipairs(row.lines)do
  if objectiveLabel(line.name)==label then
   if match then return end
   match=line
  end
 end
 return match
end
local function sharedObjectiveName(row,ref)
 if not ref.name or ref.name==''then return false end
 local kind=nativeKinds[ref.kind]
 for _,peer in ipairs(row.data.refs)do
  if peer~=ref and peer.role=='A'and nativeKinds[peer.kind]==kind and peer.name==ref.name then return true end
 end
 return false
end
local function objectiveStatus(row,ref)
 local typeName=nativeKinds[ref.kind]
 local name=objectiveName(ref)
 local creature=ref.kind=='U'and objectiveLabel(name)
 local n,match,exact,exactCount=0,nil,nil,0
 for _,line in ipairs(row.lines)do
  if line.kind==typeName then
   n=n+1;match=line
  end
  if creature and (observationText(line.name,creature)or dialogueText(line.name,creature))
   or (name and line.kind==typeName and (line.name==name or line.name==name..' slain'
     or line.name==name..' killed' or line.name==name..' destroyed'))then
   exact,exactCount=line,exactCount+1
  end
 end
 if exactCount==1 and not sharedObjectiveName(row,ref)then return exact end
 -- Only infer a match where both sides have a single objective of this type.
 if n~=1 then return end
 local refs=0
 for _,item in ipairs(row.data.refs)do
  if item.role=='A'and nativeKinds[item.kind]==typeName then refs=refs+1 end
 end
 if refs==1 then return match end
end
local function endpointKind(ref)
 return ref.kind=='U'or ref.kind=='O'
end
local function lineDone(line)
 return line and (line.done or line.current and line.count and line.count>0 and line.current>=line.count)
end
local function objectiveDone(ref,line)
 if lineDone(line)then return true end
 if line and line.count and line.count>0 then return false end
 return ref.kind=='I'and (ref.count or 0)>0 and GetItemCount and (GetItemCount(ref.id)or 0)>=ref.count
end
local function awaitingItemGoal(row)
 for _,ref in ipairs(row.data.refs)do
  if ref.role=='A'and ref.kind=='I'and not objectiveDone(ref,objectiveStatus(row,ref))then return true end
 end
 return false
end
local function awaitingObjectGoal(objects,finished)
 if not finished then return true end
 for _,id in ipairs(objects)do
  if not finished[id]then return true end
 end
 return false
end
local function preparationLine(row,ref,count)
 local name=objectiveName(ref)
 for _,line in ipairs(row.lines)do
  if line.kind=='item'and line.name==name then return line,true end
 end
 return {name=name,kind='item',current=math.min(count,ref.count),count=ref.count}
end
function M.ComponentStockChanged()
 for id,count in pairs(M.componentStock)do
  if (GetItemCount(id)or 0)~=count then return true end
 end
end
local function unfinishedLine(quest,except)
 for _,line in ipairs(quest.lines)do
  if line~=except and not lineDone(line)then return line end
 end
end
local interactionVerbs={
 U={'speak with ','speak to ','talk to ','talk with ','report to ','return to ','meet '},
 O={'interact with ','read ','inspect ','examine ','search ','open ','activate ','use '},
}
local function directsToEndpoint(ref,line)
 if not line or (line.count and line.count>1)or not ref.name or ref.name==''then return false end
 local endpoint=ref.name:lower()
 local text=line.name:lower():gsub('%.%s*$','')
 if ref.kind=='O'and line.kind=='object'and text==endpoint then return true end
 for _,verb in ipairs(interactionVerbs[ref.kind])do
  if text==verb..endpoint then return true end
 end
 return false
end
local function interactionLine(quest,ref)
 if not endpointKind(ref)then return end
 for _,line in ipairs(quest.lines)do
  if directsToEndpoint(ref,line)then return line end
 end
end
local function isHandoff(detail,quest)
 if not detail or detail.dialogue or quest.failed or not endpointKind(detail.ref)or detail.ref.count>1
    or unfinishedLine(quest,detail.line)then return false end
 local text=detail.line and detail.line.text:lower()
 if text then
  if text:find('slain',1,true)or text:find('killed',1,true)or text:find('destroyed',1,true)or text:match('^kill ')then return false end
 end
 if directsToEndpoint(detail.ref,detail.line)then return true end
 for _,finish in ipairs(quest.data.refs)do
  if finish.role=='F'and finish.kind==detail.ref.kind and finish.id==detail.ref.id then
   -- A counted creature objective can be combat or escort even at the turn-in NPC.
   return finish.kind=='O'or not (detail.line and detail.line.count)
  end
 end
 return false
end
local function rememberPrerequisites(quest)
 local prior=quest and quest.prior
 if not prior then return end
 if prior:sub(1,1)=='&'and not prior:find(';',1,true)then
  for id in prior:gmatch('%d+')do M.inferred[tonumber(id)]=true end
 else
  -- A single completed prerequisite is certain once its follow-up is in
  -- the log. A choice of prerequisites does not prove which was completed.
  local id=prior:match('^%+(%d+)$')
  if id then M.inferred[tonumber(id)]=true end
 end
end
function M.Snapshot(yield,settings)
 local itemTooltips=not settings or settings.itemTooltips~=false
 local active,order,total=capture(false,itemTooltips)
 if total and not InCombatLockdown()and not(QuestLogFrame and QuestLogFrame:IsShown())
    and ExpandQuestHeader and CollapseQuestHeader then
  active,order=expandSnapshot(itemTooltips)
 elseif total then
  -- Retain the last known state of hidden rows until a full read is possible.
  for _,id in ipairs(M.order)do
   if #order>=total then break end
   if not active[id]then
    local old=M.active[id]
    active[id]={id=id,title=old.title,logLevel=old.logLevel,logCategory=old.logCategory,logDaily=old.logDaily,
     done=old.done,failed=old.failed,watched=old.watched,lines=old.lines,specialItem=old.specialItem}
    order[#order+1]=id
   end
  end
 end
 local units,items,badges,zoneBadges,namedBadges={}, {}, {}, {}, {}
 local objects,itemGoals,componentStock,bagItems={},{},{},{}
 local completionChanged
 for _,id in ipairs(M.order)do
  local old=M.active[id]
  if old.done and not active[id]then completionChanged=true;break end
 end
 local playerLevel=UnitLevel('player')
 local lowestGreen=playerLevel-greenRange(playerLevel)
 for _,id in ipairs(order)do
  local row=active[id]
  row.completion=completion(row)
  row.data=D.Quest(id)
  local level=M.QuestLevel(row)
  row.lowLevel=level and level<lowestGreen
  rememberPrerequisites(row.data)
  row.draw={}
  local visible=M.QuestVisible(row,settings)
  if row.data and visible then
   local handoffs,needsComponents,finishedObjects
   for _,ref in ipairs(row.data.refs)do
    local requiredObjects=ref.requiredObjects
    if ref.role=='P'and not requiredObjects and needsComponents==nil then
     needsComponents=not row.done and not row.failed and awaitingItemGoal(row)
    end
    local needsSupply=requiredObjects and not row.done and not row.failed
     and awaitingObjectGoal(requiredObjects,finishedObjects)
    if ref.role=='A'or ref.role=='P'and (needsSupply or not requiredObjects and needsComponents)then
     local labeled=ref.role=='A'and labeledObjective(row,ref)
     local interaction
     if endpointKind(ref)then
      if labeled then
       if directsToEndpoint(ref,labeled)then interaction=labeled end
      elseif ref.role~='A'or not sharedObjectiveName(row,ref)then
       interaction=interactionLine(row,ref)
      end
     end
     local line,native
     if ref.role=='P'then
      local count=componentStock[ref.id]or (GetItemCount and GetItemCount(ref.id))or 0
      if GetItemCount then componentStock[ref.id]=count end
      line,native=preparationLine(row,ref,count)
     else line=labeled or interaction or objectiveStatus(row,ref) end
     local dialogue
     if ref.kind=='U'and not row.failed and (ref.count or 0)<=1 and
      (ref.objectiveText or not interaction or line and line.count)then
      dialogue,line=dialogueObjective(row,ref,line)
     end
     local style=interaction and not row.failed and not dialogue and 'handoff'or 'objective'
     local detail={ref=ref,style=style,quest=row,line=line}
     detail.dialogue=dialogue
     if style=='objective'and ref.kind=='U'then
      local target=objectiveLabel(ref.name)
      detail.observation=observationText(line and line.name,target)or observationText(ref.objectiveText,target)
     end
     if ref.role=='P'and not native then
      row.preparation=row.preparation or {}
      row.preparation[#row.preparation+1]=detail
     elseif line and line.name==''then
      row.objectiveNames=row.objectiveNames or {}
      row.objectiveNames[line]=objectiveName(ref)
     end
     if ref.kind=='I'or ref.kind=='R'then
      if not itemGoals[ref.id]and not row.failed then itemGoals[ref.id]=detail end
      if itemTooltips then append(bagItems,ref.id,detail)end
     end
     if not row.failed then indexObjects(objects,detail)end
     local done=not row.done and objectiveDone(ref,line)
     if done and ref.role=='A'and ref.kind=='O'then
      finishedObjects=finishedObjects or {};finishedObjects[ref.id]=true
     end
     if not row.done and not done then
      row.draw[#row.draw+1]=detail
      if style=='handoff'or dialogue then
       handoffs=handoffs or {};handoffs[ref.kind..ref.id]=true
      end
      local symbol=M.Symbol(detail)
      if ref.kind=='U'then append(units,ref.id,detail);setBadge(badges,ref.id,symbol)
      elseif ref.kind=='I'or ref.kind=='R'then
       append(items,ref.id,detail)
       for unit in ref.units:gmatch('%d+')do
        local id=tonumber(unit)
        append(units,id,detail);setBadge(badges,id,symbol)
       end
      end
      indexBadgeNames(zoneBadges,namedBadges,detail,symbol)
     end
    end
   end
   local finalInteraction
   local endpointOnly=not row.done and not row.failed and #row.draw==0
   if endpointOnly then
    finalInteraction=unfinishedLine(row)
    if finalInteraction and unfinishedLine(row,finalInteraction)then endpointOnly=false end
   end
   local sole=#row.draw==1 and row.draw[1]or nil
   if sole and sole.style~='handoff'and isHandoff(sole,row)then
    sole.style='handoff'
    handoffs={[sole.ref.kind..sole.ref.id]=true}
    if sole.ref.kind=='U'then
     setBadge(badges,sole.ref.id,'turnin');indexBadgeNames(zoneBadges,namedBadges,sole,'turnin')
    end
   end
   for _,ref in ipairs(row.data.refs)do
    if ref.role=='F'and not (handoffs and handoffs[ref.kind..ref.id])then
     local interaction=not row.failed and interactionLine(row,ref)
     local available=interaction and not lineDone(interaction)or endpointOnly and endpointKind(ref)and not finalInteraction
     local style=row.done and 'turnin'or available and 'handoff'or 'pending'
     local detail={ref=ref,style=style,quest=row}
     row.draw[#row.draw+1]=detail
     if style~='pending'and ref.kind=='U'then
      append(units,ref.id,detail);setBadge(badges,ref.id,'turnin')
      indexBadgeNames(zoneBadges,namedBadges,detail,'turnin')
     end
    end
   end
  end
  if itemTooltips and visible and row.specialItem then append(bagItems,row.specialItem,{quest=row})end
  yield()
 end
 M.active,M.order,M.units,M.items=active,order,units,items
 M.bagItems=bagItems
 M.objects,M.itemGoals=objects,itemGoals
 M.componentStock=componentStock
 M.badges,M.zoneBadges,M.namedBadges=badges,zoneBadges,namedBadges
 return completionChanged
end

local raceNames={Human=1,Orc=2,Dwarf=4,NightElf=8,Scourge=16,Tauren=32,Gnome=64,Troll=128,BloodElf=512,Draenei=1024}
local classNames={WARRIOR=1,PALADIN=2,HUNTER=4,ROGUE=8,PRIEST=16,DEATHKNIGHT=32,SHAMAN=64,MAGE=128,WARLOCK=256,DRUID=1024}
local clothOffers={['A Donation of Wool']=true,['A Donation of Silk']=true,
 ['A Donation of Mageweave']=true,['A Donation of Runecloth']=true,['Additional Runecloth']=true}
function M.QuestVisible(quest,settings)
 if not settings then return true end
 local data=quest.data or quest
 if E.QuestingLoader.IsIgnored(data.id,settings,D.provider)then return false end
 local title=data.title or ''
 if settings.hidePvPQuests and (quest.logCategory=='PvP'or data.category=='PvP'
  or title=='Call to Skirmish'or title:find('^Call to Skirmish:'))then return false end
 if settings.hideClothTurnIns and clothOffers[title]then return false end
 return not E.QuestingLoader.SuppressesCommission(title,settings,D.provider)
end
function M.SkillRanks()
 local ranks={}
 if GetNumSkillLines and GetSkillLineInfo then
  for i=1,GetNumSkillLines()do
   local name,header,_,rank=GetSkillLineInfo(i)
   if name and not truth(header)and rank then ranks[name]=rank end
  end
 end
 if GetProfessions and GetProfessionInfo then
  for _,index in pairs({GetProfessions()})do
   local name,_,rank=GetProfessionInfo(index)
   if name and rank then ranks[name]=rank end
  end
 end
 return ranks
end
local function includes(mask,value)
 if mask==0 or mask==-1 then return true end
 return value and math.floor(mask/value)%2==1
end
function M.EligibilityContext(settings)
 local level=UnitLevel('player')
 return {level=level,green=greenRange(level),
         race=raceNames[select(2,UnitRace('player'))],class=classNames[select(2,UnitClass('player'))],
         complete=M.complete,inferred=M.inferred,active=M.active,settings=settings,faction=UnitFactionGroup and UnitFactionGroup('player')}
end
function M.QuestIdentityMatches(quest,context)
 return includes(quest.races,context.race)and includes(quest.classes,context.class)
end
function M.QuestProfessionMatches(quest,context)
 if quest.skill>0 then
  local name=requiredProfession(quest)
  if not name then return false end
  if not context.skills then context.skills=M.SkillRanks()end
  return context.skills[name] and context.skills[name]>=quest.rank
 end
 return true
end
function M.CharacterCanAccept(quest,context)
 return M.QuestIdentityMatches(quest,context)and M.QuestProfessionMatches(quest,context)
end
function M.IsLowLevelOffer(quest,context)
 local level=M.QuestLevel(quest)
 return level and level<context.level-context.green
end
local function prerequisiteMet(mode,id,completed,active,inferred)
 if mode=='@'or mode=='^'then return active[id]end
 return completed[id]or (inferred and inferred[id])
end
local function meetsPrerequisites(rules,completed,active,inferred)
 for rule in rules:gmatch('[^;]+')do
  local mode=rule:sub(1,1)
  local all=mode=='&'or mode=='^'
  local satisfied=false
  for prior in rule:gmatch('%d+')do
   local ok=prerequisiteMet(mode,tonumber(prior),completed,active,inferred)
   if ok then
    satisfied=true
    if not all then break end
   elseif all then
    satisfied=false;break
   end
  end
  if satisfied then return true end
 end
 return false
end
function M.MissingQuestPrerequisites(quest,context)
 local prior,completed=quest.prior,context.complete
 if prior==''then return end
 if not completed then return prior,'unknown' end
 if meetsPrerequisites(prior,completed,context.active,context.inferred)then return end
 local rules={}
 for rule in prior:gmatch('[^;]+')do
  local mode,missing=rule:sub(1,1),{}
  for id in rule:gmatch('%d+')do
   if not prerequisiteMet(mode,tonumber(id),completed,context.active,context.inferred)then missing[#missing+1]=id end
  end
  if #missing>0 then rules[#rules+1]=mode..table.concat(missing,',')end
 end
 if #rules>0 then return table.concat(rules,';'),'missing' end
end
function M.OfferState(quest,context,includeTrivial)
 local completed,active,inferred=context.complete,context.active,context.inferred
 local level=context.level
 if not completed or active[quest.id]or completed[quest.id]or (inferred and inferred[quest.id])
  or quest.blocked or not M.QuestVisible(quest,context.settings)
  or quest.level>level+2 or (quest.maximum>0 and level>quest.maximum)
  or (quest.level>level and quest.recommended>level+5)
  or not M.CharacterCanAccept(quest,context)then return end
 for guid in quest.exclusive:gmatch('%d+')do
  local id=tonumber(guid)
  if completed[id]or active[id]or (inferred and inferred[id])then return end
 end
 if quest.prior~=''and not meetsPrerequisites(quest.prior,completed,active,inferred)then return end
 if quest.level>level then return 'upcoming' end
 if M.IsLowLevelOffer(quest,context)then
  return (includeTrivial or not context.settings or not context.settings.hideLowLevelOffers)and 'trivial'or nil
 end
 return 'available'
end
function M.ReadCompleted()
 if not GetQuestsCompleted then return end
 local result={}
 local success,returned=pcall(GetQuestsCompleted,result)
 if success then M.complete=type(returned)=='table'and returned or result end
end
function M.Clear()
 M.active,M.order,M.units,M.items={}, {}, {}, {}
 M.bagItems={}
 M.objects,M.itemGoals={},{}
 M.badges,M.zoneBadges,M.namedBadges={}, {}, {}
 M.inferred,M.componentStock={},{}
 M.complete=nil
end
end
