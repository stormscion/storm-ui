-- Localized 3.3.5 loot/progress ingestion. Item data can arrive after the chat event.
do
local E=EpochModsStormscion
local M=E.TextDisplays
local feed=M.NewFeed('loot',6,244,30,23,14)
feed.group='loot'
local cfg,enabled
function M.ShowLoot(label,icon,count,r,g,b,quest,crit,sample,progress,quality,link)
 local row=M.Show(feed,label,icon,count,r,g,b,quest,crit,sample,progress,quality)
 if row and not sample and enabled and cfg.history and E.SessionReview then
  E.SessionReview.Loot(label,icon,count or progress,link)
 end
 if row and row.icon.epochLootBorderActive then E.SetItemBorderAlpha(row.icon,.64)end
end
local lootEvents={'CHAT_MSG_LOOT','CHAT_MSG_MONEY','CHAT_MSG_SKILL','CHAT_MSG_SYSTEM','CURRENCY_DISPLAY_UPDATE','SKILL_LINES_CHANGED'}
local questEvents={'QUEST_LOG_UPDATE','PLAYER_ENTERING_WORLD'}
local coins={
 {global='GOLD_AMOUNT',name='Gold',copper=10000,color='ffffd56a'},
 {global='SILVER_AMOUNT',name='Silver',copper=100,color='ffd4dbe3'},
 {global='COPPER_AMOUNT',name='Copper',copper=1,color='ffe39861'},
}
local skillIcon=[[Interface\Icons\INV_Misc_Book_09]]
local professionIcon=[[Interface\Icons\INV_Misc_Book_09]]
local lootPatterns,moneyPatterns,skillPatterns
local jobs,byKey,pool={}, {}, {}
local tokens,tokenNames,specialCounts={}, {}, {}
local skillIcons,professionNames,lastSkill={}, {}, {}
local nextTokens=0
local professionsDirty=true
local professionSpells={2259,2018,7411,4036,2366,45357,25229,2108,2575,8613,3908,2550,3273,7620}
local combatSkills={
 {'Axes',196,'INV_Axe_01'},{'Two-Handed Axes',197,'INV_Axe_09'},
 {'Maces',198,'INV_Mace_01'},{'Two-Handed Maces',199,'INV_Mace_02'},
 {'Swords',201,'INV_Sword_04'},{'Two-Handed Swords',202,'INV_Sword_24'},
 {'Polearms',200,'INV_Spear_05'},{'Staves',227,'INV_Staff_08'},
 {'Daggers',1180,'INV_Weapon_ShortBlade_01'},{'Fist Weapons',15590,'INV_Gauntlets_04'},
 {'Bows',264,'INV_Weapon_Bow_05'},{'Guns',266,'INV_Weapon_Rifle_01'},
 {'Crossbows',5011,'INV_Weapon_Crossbow_01'},{'Thrown',2567,'INV_ThrowingKnife_01'},
 {'Wands',5009,'INV_Wand_01'},{'Unarmed',203,'Ability_GolemThunderClap'},
 {'Defense',204,'Ability_Warrior_DefensiveStance'},{'Dual Wield',674,'Ability_DualWield'},
}
local defenseIcon=[[Interface\Icons\Ability_Warrior_DefensiveStance]]
local function literal(s)return (s:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])','%%%1'))end
local function compile(format,whole)
 if type(format)~='string'then return end
 local parts,order={},{};local from,firstArg,fields=1,1,0
 while true do
  local first,last,position,mode=format:find('%%(%d*)%$?([sd])',from)
  if not first then break end
  fields=fields+1
  order[tonumber(position)or fields]=fields
  if fields==1 then firstArg=tonumber(position)or 1 end
  parts[#parts+1]=literal(format:sub(from,first-1))
  parts[#parts+1]=mode=='d'and'(%d+)'or'(.-)'
  from=last+1
 end
 if fields==0 then return end
 parts[#parts+1]=literal(format:sub(from))
 local pattern=table.concat(parts)
 return {pattern=whole and '^'..pattern..'$'or pattern,swap=firstArg==2,order=order}
end
M.CompileLootFormat=compile
local function formats(...)
 local result,seen={},{}
 for i=1,select('#',...)do
  local name=select(i,...);local value=_G[name]
  if value and not seen[value]then
   local compiled=compile(value,true)
   if compiled then result[#result+1]=compiled;seen[value]=true end
  end
 end
 return result
end
local function parse(compiled,text)
 for _,entry in ipairs(compiled)do
  local a,b=text:match(entry.pattern)
  if a then if entry.swap then return b,a end;return a,b end
 end
end
local function initFormats()
 lootPatterns=formats('LOOT_ITEM_SELF_MULTIPLE','LOOT_ITEM_SELF','LOOT_ITEM_CREATED_SELF_MULTIPLE','LOOT_ITEM_CREATED_SELF',
  'LOOT_ITEM_PUSHED_SELF_MULTIPLE','LOOT_ITEM_PUSHED_SELF')
 moneyPatterns=formats('LOOT_MONEY_SPLIT','YOU_LOOT_MONEY')
 skillPatterns=formats('SKILL_RANK_UP','ERR_SKILL_UP_SI')
 for _,coin in ipairs(coins)do
  local localized=compile(_G[coin.global],false)
  coin.pattern=localized and localized.pattern
  coin.texturePattern='(%d+)%s*|T[Ii]nterface\\MoneyFrame\\UI%-'..coin.name..'Icon:[^|]*|t'
 end
end
function M.ParseLootMoney(message)
 if type(message)~='string'then return 0 end
 if not moneyPatterns then initFormats()end
 local amount=parse(moneyPatterns,message)
 if not amount then return 0 end
 local copper=0
 for _,coin in ipairs(coins)do
  local value=coin.pattern and amount:match(coin.pattern)or amount:match(coin.texturePattern)
  if value then copper=copper+tonumber(value)*coin.copper end
 end
 return copper
end
local function moneyText(copper)
 local parts={}
 for _,coin in ipairs(coins)do
  local value=math.floor(copper/coin.copper);copper=copper%coin.copper
  if value>0 then
   parts[#parts+1]='|c'..coin.color..value..'|r|TInterface\\MoneyFrame\\UI-'..coin.name..'Icon:14:14:0:0|t'
  end
 end
 return '+ '..table.concat(parts,'  ')
end
local function queue(key,link,id,count,currencyIcon)
 if E.CountSample then E.CountSample('loot')end
 local now=GetTime();local job=byKey[key]
 if job and now-job.started<=.24 then
  if E.CountSample then E.CountSample('merged')end
  job.count=job.count+count;return
 end
 if #jobs>=32 then return end
 job=table.remove(pool)or {}
 job.key,job.link,job.id,job.count=key,link,id,count
 job.currencyIcon=currencyIcon
 job.started,job.due,job.deadline=now,now+.24,now+1
 byKey[key]=job;jobs[#jobs+1]=job;M.Wake()
end
local function forget(index,job)
 table.remove(jobs,index)
 if byKey[job.key]==job then byKey[job.key]=nil end
 job.key,job.link,job.id=nil,nil,nil
 pool[#pool+1]=job
end
local function currency(name,count,extra,icon,id,notify)
 if not name then return end
 if extra==1 or extra==2 then
  local old=specialCounts[extra];specialCounts[extra]=count
  if notify and cfg.money and type(count)=='number'and type(old)=='number'and count>old then
   local faction=UnitFactionGroup and UnitFactionGroup('player')
   icon=icon or(extra==1 and [[Interface\PVPFrame\PVP-ArenaPoints-Icon]]or faction and('Interface\\TargetingFrame\\UI-PVP-'..faction))
   queue('currency:'..extra,nil,nil,count-old,icon or M.unknownIcon)
  end
  return
 end
 if type(id)=='number'and id>0 then tokens[id]=icon or false end
 tokenNames[name]=icon or false
end
local function refreshTokens(notify)
 if GetCurrencyListSize and GetCurrencyListInfo then
  for index=1,GetCurrencyListSize()do
   local name,header,_,_,_,count,extra,icon,id=GetCurrencyListInfo(index)
   if header~=true and header~=1 then
    if type(extra)=='string'and not icon then icon,extra=extra,nil end
    currency(name,count,extra,icon,id,notify)
   end
  end
 end
 if GetBackpackCurrencyInfo then
  for index=1,3 do currency(GetBackpackCurrencyInfo(index))end
 end
 nextTokens=GetTime()+.6
end
local function refreshProfessions()
 wipe(professionNames);wipe(skillIcons)
 for _,spec in ipairs(combatSkills)do
  local icon='Interface\\Icons\\'..spec[3];local localized=GetSpellInfo(spec[2])
  skillIcons[spec[1]]=icon;if localized then skillIcons[localized]=icon end
 end
 for _,id in ipairs(professionSpells)do
  local name,_,icon=GetSpellInfo(id)
  if name then professionNames[name]=true;skillIcons[name]=icon end
 end
 if GetNumSkillLines and GetSkillLineInfo then
  local category;local primary=(TRADE_SKILLS or'Professions'):gsub(':$','')
  local secondary=(SECONDARY_SKILLS or'Secondary Skills'):gsub(':$','')
  for index=1,GetNumSkillLines()do
   local name,header,_,_,_,_,_,abandonable=GetSkillLineInfo(index)
   if name then
    if header==true or header==1 then category=name:gsub(':$','')
    elseif category==primary or category==secondary or abandonable==true or abandonable==1 then professionNames[name]=true end
   end
  end
 end
 professionsDirty=false
end
local function skill(message)
 local name,rank=parse(skillPatterns,message)
 if not name or not rank then return end
 local now=GetTime();local previous=lastSkill[name]
 if previous and previous.rank==rank and now-previous.time<1 then return end
 lastSkill[name]={rank=rank,time=now}
 if professionsDirty then refreshProfessions()end
 local profession=professionNames[name]
 local combat=E.CombatText
 local routed=combat and combat.SkillNoticeOwnsOutput()
 local show=profession and cfg.professions or not profession and cfg.skills
 if not(routed or show)then return end
 local icon=skillIcons[name]
 if not icon then
  icon=select(3,GetSpellInfo(name))or(profession and professionIcon or skillIcon)
  skillIcons[name]=icon
 end
 if routed and combat.ShowSkillNotice(name,rank,icon)then return end
 if show then M.ShowLoot(name,icon,rank,profession and .47 or .69,.84,profession and .68 or .97)end
end
local function isQuest(class)
 if not class then return false end
 local questClass=ITEM_CLASS_QUESTITEM or ITEM_CLASS_QUEST
 if not questClass and GetItemClassInfo then questClass=GetItemClassInfo(12)end
 return class==(questClass or 'Quest')
end
-- Maps use their ID-resolved quest snapshot. Loot can also work with the
-- quest runtime unloaded, using a name index rebuilt only after the log changes.
local questItems,questItemsDirty={},true
local function parseObjective(text)
 local name,current,total=text:match('^%s*(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$')
 return name or text,tonumber(current),tonumber(total)
end
local function readQuestItems()
 wipe(questItems);questItemsDirty=false
 if not(GetNumQuestLogEntries and GetQuestLogTitle and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard)then return end
 for index=1,GetNumQuestLogEntries()do
  local _,_,_,_,header,_,complete=GetQuestLogTitle(index)
  if header~=true and header~=1 and complete~=-1 then
   for objective=1,GetNumQuestLeaderBoards(index)or 0 do
    local text,kind=GetQuestLogLeaderBoard(objective,index)
    if kind=='item'and text then
     local label,current,required=parseObjective(text)
     if not questItems[label]and required and required>0 then questItems[label]=current..'/'..required end
    end
   end
  end
 end
end
local function itemProgress(name,goal)
 if goal then
  local _,progress=E.QuestModel.Description(goal)
  if progress then return progress end
 end
 if not name then return end
 if questItemsDirty then readQuestItems()end
 return questItems[name]
end
E.QuestObjectiveProgress={Parse=parseObjective,Lookup=itemProgress}
local function finish(job,now)
 if job.currencyIcon then
  if cfg.money then M.ShowLoot('+'..job.count,job.currencyIcon,nil,.98,.85,.50)end
  return true
 end
 if job.key=='money'then
  if cfg.money then M.ShowLoot(moneyText(job.count),nil,nil,.98,.85,.50)end
  return true
 end
 local name,_,quality,_,_,class,_,_,_,icon,value=GetItemInfo(job.link)
 if not name and now<job.deadline then job.due=now+.13;return false end
 name=name or job.link:match('|h%[(.-)%]|h')
 local token=tokens[job.id]
 if token==nil and name then token=tokenNames[name]end
 if token~=nil then
  if cfg.money then M.ShowLoot('+'..job.count,token or icon or M.unknownIcon,nil,.98,.85,.50)end
  return true
 end
 local quest=isQuest(class)
 local model=E.QuestModel
 local goal=model and model.itemGoals and model.itemGoals[job.id]
 local progress=itemProgress(name,goal)
 quest=quest or progress~=nil
 if (quest and not cfg.quests)or(not quest and not cfg.items)then return true end
 local minimum=math.max(0,tonumber(cfg.minValue)or 0)
 if not quest and minimum>0 and (value or 0)*job.count<minimum then return true end
 local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
 M.ShowLoot(name or('Item '..job.id),icon or M.unknownIcon,job.count>1 and 'x'..job.count or nil,
  color and color.r,color and color.g,color and color.b,quest,nil,nil,progress,quality or 1,job.link)
 return true
end
function M.SkillNoticeOwnsOutput()return enabled end
function M.ApplyLoot(settings)
 cfg=settings;enabled=cfg.enabled==true
 if E.SessionReview and not(enabled and cfg.history)then E.SessionReview.ClearLoot()end
 while #jobs>0 do forget(#jobs,jobs[#jobs])end
 wipe(tokens);wipe(tokenNames);wipe(specialCounts);wipe(lastSkill)
 professionsDirty=true;nextTokens=0
 M.Clear(feed);M.Place(feed,cfg.x,cfg.y,cfg.scale,cfg.backdrop)
 M.Register(lootEvents,enabled)
 if M.Rolls then M.Rolls.Apply(enabled and cfg.rolls~=false)end
 M.Register(questEvents,enabled)
 questItemsDirty=true
 if not enabled then wipe(questItems)end
 if enabled then initFormats();refreshTokens(false)end
end
function M.LootTick(now)
 if not enabled then return false end
 if #jobs>0 and now>=jobs[1].due and now>=nextTokens then refreshTokens(false)end
 local index=1
 while index<=#jobs do
  local job=jobs[index]
  if now>=job.due and finish(job,now)then forget(index,job)else index=index+1 end
 end
 return #jobs>0
end
function M.LootEvent(event,message)
 if M.Rolls and M.Rolls.enabled then M.Rolls.Event(event,message)end
 if event=='QUEST_LOG_UPDATE'or event=='PLAYER_ENTERING_WORLD'then questItemsDirty=true;return end
 if not enabled or M.preview.loot then return end
 if event=='CURRENCY_DISPLAY_UPDATE'then refreshTokens(true);return end
 if event=='SKILL_LINES_CHANGED'then professionsDirty=true;return end
 if type(message)~='string'then return end
 if event=='CHAT_MSG_LOOT'and(cfg.items or cfg.quests or cfg.money)then
  local link,count=parse(lootPatterns,message)
  if not link then return end
  local key=link:match('|H(item:%d+[^|]*)|h')
  local id=key and tonumber(key:match('^item:(%d+)'))
  if id and id>0 then queue(key,link,id,math.max(1,tonumber(count)or 1))end
 elseif event=='CHAT_MSG_MONEY'and cfg.money then
  local copper=M.ParseLootMoney(message)
  if copper>0 then queue('money',nil,nil,copper)end
 elseif (event=='CHAT_MSG_SKILL'or event=='CHAT_MSG_SYSTEM')then skill(message)end
end
function M.PreviewLoot()
 M.Clear(feed)
 M.ShowLoot('Elixir of Fortitude',[[Interface\Icons\INV_Potion_43]],'x3',.96,.96,.96,nil,nil,true,nil,1)
 M.ShowLoot('Mooncloth Robe',[[Interface\Icons\INV_Chest_Cloth_20]],nil,.19,.63,1,nil,nil,true,nil,3)
 M.ShowLoot('Quest Relic',[[Interface\Icons\INV_Misc_Gem_Pearl_05]],'x2',.98,.89,.57,true,nil,true,'3/10')
 M.ShowLoot(moneyText(11205),nil,nil,.98,.85,.50,nil,nil,true)
 M.ShowLoot('Alchemy',[[Interface\Icons\Trade_Alchemy]],'259',.47,.84,.68,nil,nil,true)
 M.ShowLoot('Defense',defenseIcon,'226',.69,.84,.97,nil,nil,true)
end
end

