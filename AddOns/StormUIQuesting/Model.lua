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
 if not GetNumQuestLogEntries or not GetQuestLogTitle then return active,order,nil,false end
 local entries,total=GetNumQuestLogEntries()
 if type(entries)~='number'or entries<0 or entries%1~=0 then return active,order,nil,false end
 local collapsed,missing
 for index=1,entries do
  local title,level,tag,_,header,closed,complete,daily,id=GetQuestLogTitle(index)
  if header then
   if truth(closed)then collapsed=true end
  elseif type(id)=='number'and id>0 and id%1==0 and not active[id]then
   local category=type(tag)=='string'and tag~=''and (tag=='PVP'and 'PvP'or tag)or nil
   local record={id=id,title=title,logIndex=index,logLevel=level,logCategory=category,logDaily=truth(daily),
    done=truth(complete),failed=complete==-1,watched=IsQuestWatched and truth(IsQuestWatched(index)),lines={}}
   if itemTooltips and GetQuestLogSpecialItemInfo then
    local link=GetQuestLogSpecialItemInfo(index)
    record.specialItem=link and tonumber(link:match('item:(%d+)'))
   end
   record.objectiveCount=GetNumQuestLeaderBoards and GetQuestLogLeaderBoard and GetNumQuestLeaderBoards(index)
   if type(record.objectiveCount)~='number'or record.objectiveCount<0 or record.objectiveCount%1~=0 then
    record.objectiveCount=nil
   end
   for slot=1,record.objectiveCount or 0 do
    local text,kind,done=GetQuestLogLeaderBoard(slot,index)
    if text then
     local name,current,count=parse(text)
     record.lines[#record.lines+1]={slot=slot,name=name,kind=kind,done=truth(done),current=current,count=count,text=text}
    end
   end
   active[id]=record;order[#order+1]=id
  else missing=true end
 end
 if collapsed and not expanded and #order<(total or #order)then return active,order,total,false end
 return active,order,nil,not missing and #order==total
end
local function expandSnapshot(itemTooltips)
 local closed={}
 local selection=GetQuestLogSelection and GetQuestLogSelection()
 local selected=selection and selection>0 and select(9,GetQuestLogTitle(selection))
 for index=GetNumQuestLogEntries(),1,-1 do
  local name,_,_,_,header,collapsed=GetQuestLogTitle(index)
  if name and header and truth(collapsed)then closed[name]=true;ExpandQuestHeader(index)end
 end
 local active,order,_,complete=capture(true,itemTooltips)
 for index=GetNumQuestLogEntries(),1,-1 do
  local name,_,_,_,header=GetQuestLogTitle(index)
  if header and closed[name]then CollapseQuestHeader(index)end
 end
 if selected and GetQuestLogSelection()~=selection and SelectQuestLogEntry then
  for index=1,GetNumQuestLogEntries()do
   if select(9,GetQuestLogTitle(index))==selected then SelectQuestLogEntry(index);break end
  end
 end
 return active,order,complete
end
local function append(index,key,row)
 local rows=index[key]
 if not rows then rows={};index[key]=rows end
 rows[#rows+1]=row
end
local nativeKinds={U='monster',I='item',O='object',R='object',T='event'}
local symbols={U='kill',I='collect',O='interact',R='interact',T='explore'}
local badgePriority={kill=1,observe=2,talk=3,interact=4,collect=5,turnin=6}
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
function M.PartyObjectivePercent(quest)
 local lines=quest.lines
 if not lines or not quest.objectiveCount or #lines==0 or #lines~=quest.objectiveCount then return end
 for _,line in ipairs(lines)do
  if not line.done and (not line.current or not line.count or line.count<=0)then return end
 end
 return math.floor(completion(quest)*100+.5)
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
 if type(rate)~='number'or not (rate>=5 and rate<100)then return end
 local tenths=math.floor(rate*10+.5)
 if tenths>=1000 then return '>99.9%' end
 if tenths%10==0 then return ('%d%%'):format(tenths/10)end
 return ('%.1f%%'):format(tenths/10)
end
function M.Symbol(detail)
 if detail.style=='handoff'then return 'turnin' end
 if detail.style~='objective'then return detail.style end
 if detail.observation then return 'observe' end
 if detail.dialogue then return 'talk' end
 if detail.interaction then return 'interact' end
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
 local name=detail.observation or detail.dialogue or detail.interaction
  or (ref.objectiveText and line and line.name~=''and line.name)or objectiveName(ref)or(line and line.name)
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
  if not value and not chance and detail.line and not (detail.dialogue or detail.interaction)then label=detail.line.text end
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
 local label=value:lower():gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('’',"'"):gsub('%s+',' '):match('^%s*(.-)[%.%s]*$')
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
local dialoguePrefixes={'ask ','convince ','interrogate ','notify ','speak with ','speak to ','spoken with ','spoken to ','spoke with ','spoke to ',
 'talk to ','talk with ','talked to ','talked with ','listen to ','listened to ','question ','interview ','persuade ','warn ','hear ','heard '}
local dialogueSuffixes={' spoken to',' spoken with',' talked to',' talked with',' listened to',' questioned',' interviewed',
 ' persuaded',' warned',' confronted',' dealt with',' interrogated',' convinced',' notified',"'s story heard",' story heard',"'s story","'s history heard"}
local interactionPrefixes={'interact with ','rescue ','free ','wake up ','awaken ','feed ','heal ','treat ','inoculate ',
 'tame ','capture ','escort ','salute ','inspect ','examine ','pet ','soothe ','release ','revive '}
local interactionSuffixes={' rescued',' freed',' awoken',' awakened',' fed',' healed',' treated',' inoculated',
 ' tamed',' captured',' escorted',' saluted',' inspected',' examined',' soothed',' released',' revived'}
local objectPrefixes={'interact with ','open ','opened ','activate ','activated ','read ','inspect ','examine ','search ','use ',
 'visit ','explore ','investigate ','survey ','scout ','discover ','enter ','locate ','light ','disable ','repair ','cleanse '}
local objectSuffixes={' opened',' activated',' read',' inspected',' examined',' searched',' used',' visited',' explored',
 ' investigated',' surveyed',' scouted',' discovered',' entered',' located',' lit',' disabled',' repaired',' cleansed'}
local combatPrefixes={'kill ','slay ','defeat ','destroy ','eliminate ','subdue '}
local combatSuffixes={' slain',' killed',' destroyed',' defeated',' eliminated',' subdued'}
local function afterPrefix(label,prefixes)
 for _,prefix in ipairs(prefixes)do
  if label:sub(1,#prefix)==prefix then return label:sub(#prefix+1)end
 end
end
local function matchesTarget(subject,target)
 if not subject or not target then return false end
 subject=subject:gsub('^the ',''):gsub('^%d+ ',''):gsub('^the ','')
 if subject:sub(1,#target)~=target then return false end
 local tail=subject:sub(#target+1):gsub('^es%f[%W]',''):gsub('^s%f[%W]','')
 local qualifier=tail:match('^ (%a+)')
 return tail==''or tail:match('^[,%.]')or qualifier=='in'or qualifier=='at'or qualifier=='on'
  or qualifier=='near'or qualifier=='when'or qualifier=='while'or qualifier=='about'or qualifier=='and'or qualifier=='or'
end
local function endsWithAction(label,target,suffixes,bound)
 for _,suffix in ipairs(suffixes)do
  local subject=label:sub(1,-#suffix-1)
  if label:sub(-#suffix)==suffix and (bound or matchesTarget(subject,target))then return true end
 end
end
local function dialogueSubject(label)
 return afterPrefix(label,dialoguePrefixes)or label:match('^have a talk with (.+)$')or label:match('^have a %a+ talk with (.+)$')
  or label:match('^have a conversation with (.+)$')
end
local function combatText(value,target,bound)
 local label=objectiveLabel(value)
 if not label then return false end
 local subject=afterPrefix(label,combatPrefixes)
 return subject and (bound or matchesTarget(subject,target))or endsWithAction(label,target,combatSuffixes,bound)
end
local function itemUseOn(subject,target)
 if not subject or subject:find('%f[%a]corpses?%f[%A]')or subject:find('%f[%a]remains%f[%A]')then return end
 if matchesTarget(subject,target)then return true end
 for nextTarget in subject:gsub(' or ','\n'):gsub(' and ','\n'):gmatch('[^\n]+')do
  if matchesTarget(nextTarget,target)then return true end
 end
end
-- Credit creatures also represent locations, buildings and scripted events.
-- Interpret result words only on the objective actually bound to this target.
local resultActions={}
for action,words in pairs({
 observe='visited explored investigated surveyed scouted discovered located observed spotted analyzed measured identified',
 interact='burned cleansed collected exploded placed tested returned marked targeted retrieved dropped searched planted delivered summoned created saved disabled recovered tagged activated exposed gathered deployed lured repaired lit used inoculated sampled calmed charged sprinkled applied tossed sabotaged bombarded ignited extinguished blessed purified sprayed infected administered recruited',
 talk='interrogated questioned persuaded interviewed notified convinced',
})do
 for word in words:gmatch('%S+')do resultActions[word]=action end
end
local function boundResult(label)
 if not label then return end
 local action=resultActions[label:match('(%a+)$')]
 if action then return action end
 if label:find('^visit ')or label:find('^explore ')or label:find('^survey ')or label:find('^investigate ')or label:find('^eavesdrop ')then return 'observe' end
 if label:find('^use ')or label:find('^apply ')or label:find(' used ')or label:find('^plant ')
  or label:find('^throw ')or label:find('^place ')or label:find('^activate ')or label:find(' set ablaze$')then return 'interact' end
end
local function creatureAction(value,target,bound)
 local label=objectiveLabel(value)
 if not label then return end
 if combatText(label,target,bound)then return 'kill' end
 local person=dialogueSubject(label)
 if person and (bound or matchesTarget(person:gsub("'s story.*$",''),target))
    or endsWithAction(label,target,dialogueSuffixes,bound)then return 'talk' end
 if observationText(value,target)then return 'observe' end
 local useTarget=label:match('%f[%a]use .- on (.+)$')or label:match('%f[%a]using .- on (.+)$')
  or label:match('%f[%a]apply .- to (.+)$')or label:match('^.+ used on (.+)$')
 if itemUseOn(useTarget,target)then return 'interact' end
 local subject=afterPrefix(label,interactionPrefixes)
 if subject and (bound or matchesTarget(subject,target))or endsWithAction(label,target,interactionSuffixes,bound)then return 'interact' end
 if bound and label~=target then return boundResult(label)end
end
local function soleObjective(row,ref)
 for _,other in ipairs(row.data.refs)do
  if other.role=='A'and other~=ref then return false end
 end
 return true
end
local function objectiveSummary(row)
 if row.objectiveSummary~=nil then return row.objectiveSummary end
 local prior=M.active[row.id]
 local summary=prior and prior.objectiveSummary or nil
 if not summary then
  local offers=D.offers and D.offers[D.provider]
  summary=offers and offers[row.id]
 end
 row.summaryChecked=prior and prior.summaryChecked
 local index=row.logIndex
 if not summary and not row.summaryChecked and index and GetQuestLogQuestText and GetQuestLogSelection and SelectQuestLogEntry
    and select(9,GetQuestLogTitle(index))==row.id then
  local selected=GetQuestLogSelection()
  if selected==index or selected and selected>0 and not InCombatLockdown()and not (QuestLogFrame and QuestLogFrame:IsShown())then
   if index~=selected then SelectQuestLogEntry(index)end
   local ok,_,objective=pcall(GetQuestLogQuestText)
   if index~=selected then SelectQuestLogEntry(selected)end
   if ok then
    row.summaryChecked=true
    if objective~=''then summary=objective end
   end
  end
 end
 row.objectiveSummary=summary or false
 return summary
end
-- Some Epoch summaries refer only to a group or alias, with no objective
-- labels. These are reviewed credit roles, scoped to this provider and step.
local epochCredit={}
for action,ids in pairs({
 talk={2278,26327,26557,26704,26708,26751,26787,26963,27014,27017,27045,27160,27324,27422,27437,27474,27932,31013},
 interact={26301,26331,26460,26555,26647,26669,26670,26707,26774,26788,26866,26943,27003,27013,27029,27042,27113,27138,27161,27186,27326,27328,27330,27440,27491,27494,27561,27962,28001},
 observe={26329,26951,27039,27137,27168,27340},
})do
 for _,id in ipairs(ids)do epochCredit[id]=action end
end
local collectiveDialogue={occupants=true,inhabitants=true,residents=true,people=true,workers=true,guards=true,
 villagers=true,survivors=true,witnesses=true,staff=true,prisoners=true,crew=true,refugees=true}
local function summaryAction(row,target)
 local summary=objectiveSummary(row)
 if not summary then return end
 local action,collective,combat
 for clause in summary:gmatch('[^%.!?;\r\n]+')do
  local label=objectiveLabel(clause)
  if label then
   local person=dialogueSubject(label)
   local match=creatureAction(label,target)
   if not match and person and itemUseOn(person,target)then match='talk'end
   if match=='kill'then return 'kill' end
   action=action or match
   combat=combat or combatText(label,nil,true)
   local group=person and person:gsub('^the ',''):match('^(%a+)')
   if not collective then collective=collectiveDialogue[group]end
  end
 end
 if action or not collective or combat then return action end
 -- A collective directive can cover multiple unnamed creatures, but only when
 -- the log supplies no evidence of another objective type or a combat counter.
 for _,ref in ipairs(row.data.refs)do
  if ref.role=='A'and (ref.kind~='U'or (ref.count or 0)>1 or combatText(ref.objectiveText,nil,true))then return end
 end
 for _,line in ipairs(row.lines)do if combatText(line.name,nil,true)then return end end
 return 'talk'
end
local function scriptedAction(row,ref)
 local text=objectiveLabel(ref.objectiveText)
 if not text then return end
 if text:find(' issued using ')or text:find(' insulted$')or text:find('denouncement')then return 'interact'end
 if text:find('destroyed$')or text:find('^destroy ')then
  local summary=objectiveLabel(objectiveSummary(row))or ''
  if summary:find('%f[%a]use ')or summary:find('%f[%a]using ')or text:find('hut destroyed$')then
   return 'interact'
  end
 end
 if row.id==11590 then return 'interact' end -- bind a wounded sorcerer
end
local function creatureObjective(row,ref,line)
 local target=objectiveLabel(ref.name)
 if not line and #row.lines==1 and soleObjective(row,ref)then line=row.lines[1]end
 local label=line and line.name
 -- A destroyed building can be credit for a tool, bomb or vehicle.
 local scripted=scriptedAction(row,ref)
 if scripted then return scripted,ref.objectiveText,line end
 local action=creatureAction(label,target,true)
 if action then return action,label,line end
 action=creatureAction(ref.objectiveText,target,true)
 if action then return action,ref.objectiveText,line end
 action=D.provider=='Epoch'and epochCredit[row.id]or target and summaryAction(row,target)
 -- A custom progress string often names an event proxy rather than a victim.
 -- Preserve ordinary creature counters and explicit combat instructions.
 if not action and ref.objectiveText and objectiveLabel(ref.objectiveText)~=target then
  local summary=objectiveLabel(objectiveSummary(row))or ''
  if not (summary:find('%f[%a]kill%f[%A]')or summary:find('%f[%a]slay%f[%A]')or summary:find('%f[%a]defeat%f[%A]')
    or summary:find('%f[%a]destroy%f[%A]')or summary:find('%f[%a]fight%f[%A]')or summary:find('%f[%a]eliminate%f[%A]'))then
   return 'interact',label or ref.objectiveText,line
  end
 end
 if action=='talk'then return action,'Speak with '..(ref.name or ''),line end
 if action=='observe'then return action,'Spot '..(ref.name or ''),line end
 if action=='interact'then return action,'Interact with '..(ref.name or ''),line end
 return action,nil,line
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
-- For server-specific verbs, bind a credit line only when it names one target.
-- A longer name (e.g. Intake Valve Cap) wins over a prefix (Intake Valve).
local function mentions(label,target)
 if not target then return false end
 local first,last=label:find(target,1,true)
 return first and (first==1 or not label:sub(first-1,first-1):match('%w'))
  and not label:sub(last+1,last+1):match('%w')
end
local function uniqueMention(row,ref,label,target)
 if not mentions(label,target)then return false end
 for _,peer in ipairs(row.data.refs)do
  if peer~=ref and peer.role=='A'then
   local name=objectiveLabel(peer.name)
   if mentions(label,name)and (name==target or not mentions(target,name))then return false end
  end
 end
 return true
end
local function objectiveStatus(row,ref)
 local typeName=nativeKinds[ref.kind]
 local name=objectiveName(ref)
 local target=objectiveLabel(name)
 local n,match,exact,exactCount=0,nil,nil,0
 for _,line in ipairs(row.lines)do
  if line.kind==typeName then
   n=n+1;match=line
  end
  local label=target and objectiveLabel(line.name)
  local named=label and label==target and (line.kind==typeName or line.kind=='event'and (ref.kind=='U'or ref.kind=='O'))
  local action=target and ref.kind=='U'and creatureAction(line.name,target)
  local objectAction=label and (ref.kind=='O'or ref.kind=='T')and (line.kind=='object'or line.kind=='event')
   and (matchesTarget(afterPrefix(label,objectPrefixes),target)or endsWithAction(label,target,objectSuffixes))
  local unique=label and (ref.kind=='U'or ref.kind=='O'or ref.kind=='T')
   and (line.kind==typeName or line.kind=='event')and uniqueMention(row,ref,label,target)
  -- An exact native counter outranks another step mentioning the same NPC.
  if named and not sharedObjectiveName(row,ref)then
   local duplicates=0
   for _,other in ipairs(row.lines)do
    if objectiveLabel(other.name)==target then duplicates=duplicates+1 end
   end
   if duplicates==1 then return line end
  end
  if named or action or objectAction or unique then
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
 -- Several area triggers may credit the same exploration (alternate mine
 -- entrances, camps, etc.). Only share a single explicit exploration line.
 if ref.kind=='T'and not target and match and match.name then
  local label=objectiveLabel(match.name)
  if label and (label:find('explor')or label:find('discover')or label:find('investigat')or label:find('visited'))then
   return match
  end
 end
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
 if not detail or detail.dialogue or detail.interaction or detail.observation or quest.failed or not endpointKind(detail.ref)or detail.ref.count>1
    or unfinishedLine(quest,detail.line)then return false end
 if combatText(detail.line and detail.line.name,nil,true)or combatText(detail.ref.objectiveText,nil,true)then return false end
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
 local active,order,total,complete=capture(false,itemTooltips)
 if total and not InCombatLockdown()and not(QuestLogFrame and QuestLogFrame:IsShown())
    and ExpandQuestHeader and CollapseQuestHeader then
  active,order,complete=expandSnapshot(itemTooltips)
 elseif total then
  -- Retain the last known state of hidden rows until a full read is possible.
  for _,id in ipairs(M.order)do
   if #order>=total then break end
   if not active[id]then
    local old=M.active[id]
    active[id]={id=id,title=old.title,logLevel=old.logLevel,logCategory=old.logCategory,logDaily=old.logDaily,
     done=old.done,failed=old.failed,watched=old.watched,lines=old.lines,objectiveCount=old.objectiveCount,specialItem=old.specialItem}
    order[#order+1]=id
   end
  end
 end
 local nearby=complete and E.Nearby
 local logRevision=nearby and nearby.QuestLogRevision()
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
     local action,label
     if ref.role=='A'and ref.kind=='U'and not row.done and not row.failed then
      action,label,line=creatureObjective(row,ref,line)
     end
     local style=interaction and not row.failed and not action and 'handoff'or 'objective'
     local detail={ref=ref,style=style,quest=row,line=line,dialogue=action=='talk'and label or nil,
      observation=action=='observe'and label or nil,interaction=action=='interact'and label or nil}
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
     if nearby and lineDone(line)and ref.role=='A'then
      row.nearbyCompleted=row.nearbyCompleted or {}
      row.nearbyCompleted[ref.kind..ref.id]=true
     end
     if done and ref.role=='A'and ref.kind=='O'then
      finishedObjects=finishedObjects or {};finishedObjects[ref.id]=true
     end
     if not row.done and not done then
      row.draw[#row.draw+1]=detail
      if style=='handoff'or detail.dialogue or detail.interaction then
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
 M.partyLogComplete=complete
 M.bagItems=bagItems
 M.objects,M.itemGoals=objects,itemGoals
 M.componentStock=componentStock
 M.badges,M.zoneBadges,M.namedBadges=badges,zoneBadges,namedBadges
 if nearby then nearby.QuestSnapshot(active,logRevision)end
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
 M.complete,M.partyLogComplete=nil,nil
end
end
