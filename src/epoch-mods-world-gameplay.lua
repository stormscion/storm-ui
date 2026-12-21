-- Storm UI shortcuts for quests, NPC services, and world display settings.
do
local E=EpochModsStormscion;local C,M=E and E.CPA,E and E.FeatureSettings
if not C or not M then return end
local G={};E.Gameplay=G
local function on(s,key,default)return M.On(s,key,default)end
M.Register('gameplay','quests',function(s)return{enabled=on(s,'AutomateQuests'),accept=on(s,'AutoQuestAvailable',true),acceptLowLevel=true,turnIn=on(s,'AutoQuestCompleted',true),requireKey=on(s,'AutoQuestShift'),overrideKey=math.max(1,math.min(3,tonumber(s.AutoQuestKeyMenu)or 1))}end)
M.Register('gameplay','gossip',function(s)return{enabled=on(s,'AutomateGossip')}end)
M.Register('gameplay','camera',function(s)return{enabled=on(s,'MaxCameraZoom')}end)
M.Register('gameplay','weather',function(s)return{enabled=on(s,'SetWeatherDensity'),density=math.max(0,math.min(3,tonumber(s.WeatherLevel)or 3))}end)
local function active(key)return E.ModuleEnabled('gameplay')and M.CanOwn()and M.Group('gameplay',key).enabled end
local driver=CreateFrame('Frame');G.driver=driver
local weatherAt,weatherCallback
local function clear(t)for key in pairs(t)do t[key]=nil end end
local function weatherTick(self)
 if GetTime()<weatherAt then return end
 self:SetScript('OnUpdate',nil);weatherAt=nil;local run=weatherCallback;weatherCallback=nil
 if active('weather')then run()end
end
local function scheduleWeather(callback)
 weatherAt=GetTime()+.1;weatherCallback=callback;driver:SetScript('OnUpdate',weatherTick)
end
local yes=E.CPA.IsClientFlag
local function manualDialogue(event)
 if event~='GOSSIP_SHOW'and event~='QUEST_GREETING'then return false end
 return yes(IsShiftKeyDown())
end
local directService={banker=true,vendor=true,taxi=true,stablemaster=true,battlemaster=true,auctioneer=true}
local manualService={binder=true,innkeeper=true,trainer=true,spirithealer=true,spiritguide=true}
local function maySelectGossip(alt,count,...)
 -- Each native option has a label and a service type.
 if select('#',...)~=count*2 then return false end
 for i=1,count*2,2 do
  local label,kind=select(i,...)
  if type(label)~='string'or label==''or type(kind)~='string'or kind==''or manualService[kind]then return false end
 end
 local _,kind=...
 if count==1 and kind~='gossip'and GossipFrame and ForceGossip and not yes(ForceGossip())then
  return false -- The native dialog already opens this service.
 end
 return alt or count==1 and directService[kind]==true
end
local gossipFrame=CreateFrame('Frame');G.gossipFrame=gossipFrame
local gossipNotified=false
local spokenNPC,spokenOption
local function pendingConversation()
 local model=E.QuestModel
 local id=model and model.NPCId and UnitGUID and model.NPCId(UnitGUID('npc'))
 local rows=id and model.units[id]
 if not rows then return end
 for _,detail in ipairs(rows)do
  if detail.dialogue and detail.ref.kind=='U'and detail.ref.id==id and not detail.quest.failed
   and not detail.quest.done and not (detail.line and detail.line.done)then return id end
 end
end
local function selectConversation(id,count,...)
 if select('#',...)~=count*2 then return end
 local choice,text
 for i=1,count do
  local label,kind=select(i*2-1,...)
  if kind=='gossip'then
   if choice or type(label)~='string'or label==''then return end
   choice,text=i,label
  end
 end
 if not choice or spokenNPC==id and spokenOption==text then return end
 spokenNPC,spokenOption=id,text
 SelectGossipOption(choice)
end
gossipFrame:SetScript('OnEvent',function(_,event)
 if event=='GOSSIP_CLOSED'then gossipNotified=false;spokenNPC,spokenOption=nil,nil;return end
 if event~='GOSSIP_SHOW'or not active('gossip')or manualDialogue(event)then return end
 if not (GetNumGossipOptions and GetNumGossipAvailableQuests and GetNumGossipActiveQuests and GetGossipOptions and SelectGossipOption)then return end
 if GetNumGossipAvailableQuests()~=0 or GetNumGossipActiveQuests()~=0 then return end
 if active('quests')and pendingConversation()then return end
 local count=GetNumGossipOptions()
 if type(count)~='number'or count<1 or count>32 then return end
 if not maySelectGossip(yes(IsAltKeyDown()),count,GetGossipOptions())then return end
 if not gossipNotified then
  gossipNotified=true
  E.Print('Selected an NPC dialogue option. Hold Shift to pause this shortcut.')
 end
 SelectGossipOption(1)
end)
local addon=CreateFrame('Frame')
addon.completedQuests,addon.uncompletedQuests={},{}
G.questsFrame=addon
local offerTitle,offerNPC,offerTime
local bagOffer
local function acceptLowLevel()
 return M.Group('gameplay','quests').acceptLowLevel~=false
end
local function allowedOffer(title)
 local questing=E.QuestingLoader
 return not(questing and questing.SuppressesCommission(title))
end
local function lowLevelOffer(title,questID)
 local questing=E.QuestingLoader
 if questing and questing.OfferIsLowLevel then return questing.OfferIsLowLevel(title,questID)end
end
local function allowedDifficulty(title,nativeTrivial)
 local low=lowLevelOffer(title)
 if low~=nil then return not low end
 return nativeTrivial~=true and nativeTrivial~=1
end
local function selectOffer(selectQuest,index,title)
 if not acceptLowLevel()then
  offerTitle,offerNPC,offerTime=title,UnitGUID('npc'),GetTime()
 end
 selectQuest(index)
end
local function mayAcceptDetail(title,questID)
 local allowed=allowedOffer(title)
 if allowed and not acceptLowLevel()then
  local low=lowLevelOffer(title,questID)
  if low~=nil then allowed=not low
  else allowed=offerTitle and offerNPC and offerTime
    and GetTime()-offerTime<=5 and offerNPC==UnitGUID('npc')and title==offerTitle end
 end
 return allowed
end
local function chooseGossipOffer(count,...)
 if count==0 then return true end
 local stride=select('#',...)/count
 -- Legacy clients return either three or five values per available quest.
 if stride~=3 and stride~=5 then return false end
 local includeLow=acceptLowLevel()
 for index=1,count do
  local title,_,trivial=select((index-1)*stride+1,...)
  if type(title)=='string'and allowedOffer(title)and (includeLow or allowedDifficulty(title,trivial))then
   selectOffer(SelectGossipAvailableQuest,index,title)
   return true
  end
 end
 return true
end
local function greetingOffersAvailable()
 return GetNumAvailableQuests and GetAvailableTitle and GetAvailableQuestInfo and SelectAvailableQuest
end
local function chooseGreetingOffer()
 local includeLow=acceptLowLevel()
 for index=1,GetNumAvailableQuests() do
  local title=GetAvailableTitle(index)
  if title and allowedOffer(title)and (includeLow or allowedDifficulty(title,GetAvailableQuestInfo(index)))then
   selectOffer(SelectAvailableQuest,index,title);return
  end
 end
end
function addon:QUEST_LOG_UPDATE()
 local completed,unfinished=self.completedQuests,self.uncompletedQuests
 clear(completed);clear(unfinished)
 for index=1,GetNumQuestLogEntries()do
  local title,_,_,_,header,_,status=GetQuestLogTitle(index)
  if title and not yes(header)then
   local ready=yes(status)or status==nil and GetNumQuestLeaderBoards(index)==0
   if ready then completed[title]=true else unfinished[title]=true end
  end
 end
end
local function questTitle(button)
 local title=(button:GetText()or ''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','')
 title=title:gsub('^%s*%[%d+%]%s*',''):match('^%s*(.-)%s*$')
 local completion=COMPLETE or 'Complete'
 local suffix=' ('..completion..')'
 if title:sub(-#suffix)==suffix then title=title:sub(1,-#suffix-1)end
 return title
end
local function chooseReadyGossip(count,...)
 if count==0 then return false end
 if select('#',...)~=count*4 then return nil end
 for index=1,count do
  local title,_,_,ready=select((index-1)*4+1,...)
  if type(title)=='string'and yes(ready)then SelectGossipActiveQuest(index);return true end
 end
 return false
end
local function chooseReadyGreeting()
 for index=1,GetNumActiveQuests()do
  local title,ready=GetActiveTitle(index)
  if title and yes(ready)then SelectActiveQuest(index);return true end
 end
 return false
end
local function chooseReadyButton(prefix,gossip,native)
 for index=1,32 do
  local button=_G[prefix..index]
  if button and button:IsVisible()then
   local title=questTitle(button)
   local activeQuest=gossip and button.type=='Active'or not gossip and (not native or yes(button.isActive))
   if activeQuest and addon.completedQuests[title]and not addon.uncompletedQuests[title]then
    button:Click()
    return true
   end
  end
 end
end
local function chooseOfferButton(prefix,gossip)
 if not acceptLowLevel()then return end
 for index=1,32 do
  local button=_G[prefix..index]
  if button and button:IsVisible()then
   local title=questTitle(button)
   local offer=gossip and button.type=='Available'
    or not gossip and not (yes(button.isActive)or addon.completedQuests[title]or addon.uncompletedQuests[title])
   if offer and allowedOffer(title)then button:Click();return end
  end
 end
end
local function questModifier(config)
 local key=config.overrideKey
 if key==2 then return yes(IsAltKeyDown())end
 if key==3 then return yes(IsControlKeyDown())end
 return yes(IsShiftKeyDown())
end
local function bagItemUsed(bag,slot)
 bagOffer=nil
 if not active('quests')or bag<0 or bag>(NUM_BAG_SLOTS or 4)or (MerchantFrame and MerchantFrame:IsShown())then return end
 local config=M.Group('gameplay','quests')
 if not (config.accept and config.turnIn)then return end
 local starterID
 if GetContainerItemQuestInfo then
  local _,id,accepted=GetContainerItemQuestInfo(bag,slot)
  if yes(accepted)then return end
  if type(id)=='number'and id>0 then starterID=id end
 end
 local link=not starterID and GetContainerItemLink and GetContainerItemLink(bag,slot)
 local itemID=link and tonumber(link:match('item:(%d+)'))
 if starterID or itemID then
  bagOffer={starterID=starterID,itemID=itemID,time=GetTime(),keyDown=questModifier(config),key=config.overrideKey}
 end
end
if hooksecurefunc and UseContainerItem then hooksecurefunc('UseContainerItem',bagItemUsed)end
local function handleDetail(config)
 local pending=bagOffer;bagOffer=nil
 local title=GetTitleText and GetTitleText()
 local id=GetQuestID and GetQuestID()
 if type(id)~='number'or id<=0 then id=nil end
 local keyDown=questModifier(config)
 if config.accept and config.turnIn and pending and GetTime()-pending.time<=5 then
  local questing=E.QuestingLoader
  local itemQuestID=questing and questing.ItemOfferQuestID
   and questing.ItemOfferQuestID(title,id,pending.starterID,pending.itemID)
  if itemQuestID then
   id=itemQuestID
   -- The server can open the detail window after the player releases the shortcut key.
   if pending.key==config.overrideKey then keyDown=pending.keyDown end
  end
 end
 local accept=config.accept and config.turnIn and keyDown==(config.requireKey==true)and mayAcceptDetail(title,id)
 offerTitle,offerNPC,offerTime=nil,nil,nil
 if accept then AcceptQuest()end
end
local function questCostsMoney()
 return GetQuestMoneyToGet and (GetQuestMoneyToGet()or 0)>0
end
addon:SetScript('OnEvent',function(self,event)
 if not active('quests')then return end
 if event=='QUEST_LOG_UPDATE'then self:QUEST_LOG_UPDATE();return end
 local dialogue=event=='GOSSIP_SHOW'or event=='QUEST_GREETING'
 if dialogue or event=='QUEST_FINISHED'then
  offerTitle,offerNPC,offerTime,bagOffer=nil,nil,nil,nil
 end
 local config=M.Group('gameplay','quests')
 if event=='QUEST_DETAIL'then handleDetail(config);return end
 if not config.turnIn or manualDialogue(event)or questModifier(config)~=(config.requireKey==true)then return end
 if event=='GOSSIP_SHOW'then
  local ready
  if GetNumGossipActiveQuests and GetGossipActiveQuests and SelectGossipActiveQuest then
   ready=chooseReadyGossip(GetNumGossipActiveQuests(),GetGossipActiveQuests())
  end
  if ready or chooseReadyButton('GossipTitleButton',true)then return end
  local npc=pendingConversation()
  if npc and GetNumGossipOptions and GetGossipOptions and SelectGossipOption then
   local count=GetNumGossipOptions()
   if type(count)=='number'and count>0 and count<=32 then
    -- Leave competing dialogue choices open rather than accepting a new quest.
    selectConversation(npc,count,GetGossipOptions())
    return
   end
  end
  if config.accept then
   local native=GetNumGossipAvailableQuests and GetGossipAvailableQuests and SelectGossipAvailableQuest
    and chooseGossipOffer(GetNumGossipAvailableQuests(),GetGossipAvailableQuests())
   if not native then chooseOfferButton('GossipTitleButton',true)end
  end
 elseif event=='QUEST_GREETING'then
  local nativeReady=GetNumActiveQuests and GetActiveTitle and SelectActiveQuest
  if nativeReady then
   if chooseReadyGreeting()then return end
  elseif chooseReadyButton('QuestTitleButton',false,greetingOffersAvailable())then return end
  if config.accept then
   if greetingOffersAvailable()then chooseGreetingOffer()else chooseOfferButton('QuestTitleButton',false)end
  end
 elseif event=='QUEST_PROGRESS'and not questCostsMoney()then
  if yes(IsQuestCompletable())then CompleteQuest()end
 elseif event=='QUEST_COMPLETE'and not questCostsMoney()then
  local choices=GetNumQuestChoices()
  if choices==0 or choices==1 then GetQuestReward(choices)end
 end
end)
local function applyWeather()
 local value=active('weather')and M.Group('gameplay','weather').density or 3
 if tonumber(GetCVar('weatherDensity'))~=value then SetCVar('weatherDensity',value)end
end
local function weatherCVarChanged(name)
 if type(name)~='string'then return end
 name=name:lower():gsub('_','')
 if name~='weatherdensity'and name~='particledensity'and name~='graphicsparticledensity'then return end
 if active('weather')and(name~='weatherdensity'or tonumber(GetCVar('weatherDensity'))~=M.Group('gameplay','weather').density)then
  scheduleWeather(applyWeather)
 end
end
if hooksecurefunc and SetCVar then hooksecurefunc('SetCVar',weatherCVarChanged)end
local function applyCamera()
 local value=active('camera')and 4 or 1.9
 if tonumber(GetCVar('cameraDistanceMaxFactor'))~=value then SetCVar('cameraDistanceMaxFactor',value)end
end
local cameraActive,weatherActive,questsActive
local questEvents={'GOSSIP_SHOW','QUEST_COMPLETE','QUEST_DETAIL','QUEST_FINISHED','QUEST_GREETING','QUEST_LOG_UPDATE','QUEST_PROGRESS'}
function G.ApplySettings()
 M.Initialize('gameplay')
 local quests=not not active('quests')
 if quests then for _,event in ipairs(questEvents)do addon:RegisterEvent(event)end
 else
  addon:UnregisterAllEvents();clear(addon.completedQuests);clear(addon.uncompletedQuests)
  offerTitle,offerNPC,offerTime,bagOffer=nil,nil,nil,nil
 end
 if quests and not questsActive then addon:QUEST_LOG_UPDATE()end;questsActive=quests
 local gossip=not not active('gossip')
 if gossip then gossipFrame:RegisterEvent('GOSSIP_SHOW')
 else gossipFrame:UnregisterAllEvents();gossipNotified=false end
 if gossip or quests then gossipFrame:RegisterEvent('GOSSIP_CLOSED')end
 local camera=not not active('camera');if camera or cameraActive then applyCamera()end;cameraActive=camera
 local weather=not not active('weather');if weather or weatherActive then applyWeather()end;weatherActive=weather
 if weather then driver:RegisterEvent('CVAR_UPDATE');driver:RegisterEvent('PLAYER_ENTERING_WORLD')
 else
  driver:UnregisterEvent('CVAR_UPDATE');weatherAt=nil;weatherCallback=nil;driver:SetScript('OnUpdate',nil)
  if G.enteredWorld then driver:UnregisterEvent('PLAYER_ENTERING_WORLD')end
 end
end
local function field(key,label,kind,extra)local f={key=key,label=label,type=kind or'toggle'};for k,v in pairs(extra or{})do f[k]=v end;return f end
local function enabled(key)return{key=key..'.enabled',equals=true}end
local function reset(key)
 local name='Reset'..key;G[name]=function()return M.Reset('gameplay',key)end
 return{type='action',label='Reset defaults',method=name,tooltip='Restore the default switch and settings for this feature.'}
end
function G.ResetGeneral()
 M.Reset('gameplay','camera')
 return M.Reset('gameplay','weather')
end
local schema={title='Gameplay',collapsibleSections=false,hideActions=true,focusSections='always',description='Customize camera and weather settings. Quest and dialogue shortcuts live in Automation.',sections={
 {id='quests',title='Quest automation',fields={
  field('quests.enabled','Automate quests'),
  field('quests.accept','Accept available quests',nil,{visibleWhen=enabled('quests'),tooltip='Accepts available quests when Turn in completed quests is also enabled.'}),
  field('quests.acceptLowLevel','Accept low-level quests',nil,{default=true,
   visibleWhen={key='quests.accept',equals=true},visible=function()return M.Group('gameplay','quests').enabled end,
   tooltip='Includes gray quests even when their markers are hidden. When off, offers with unknown difficulty stay manual.'}),
  field('quests.turnIn','Turn in completed quests',nil,{visibleWhen=enabled('quests'),tooltip='Prioritizes turn-ins and single dialogue options for tracked conversation objectives before new quests. Choose rewards, paid quests and ambiguous dialogue yourself.'}),
  field('quests.requireKey','Run only while key is held',nil,{visibleWhen=enabled('quests'),tooltip='When checked, hold the selected key to run quest automation. When unchecked, hold the key to pause it. Hold Shift when opening an NPC menu to pick the quest yourself.'}),
  field('quests.overrideKey','Quest shortcut key','select',{menu=true,options={[1]='Shift',[2]='Alt',[3]='Control'},visibleWhen=enabled('quests')}),reset('quests')}},
 {id='gossip',title='NPC gossip',wide=true,fields={field('gossip.enabled','Select NPC dialogue automatically',nil,{tooltip='Opens supported single-option NPC services. Hold Shift to pause or Alt to select the first custom dialogue option. Quest, trainer and innkeeper menus stay manual.'}),reset('gossip')}},
 {id='gameplay_general',title='General',columns=1,fields={
  field('camera.enabled','Extend camera zoom',nil,{tooltip='Lets you zoom the camera farther out. Your current zoom stays in place.'}),
  field('weather.enabled','Set weather density'),
  field('weather.density','Weather density','range',{min=0,max=3,step=1,valueLabels={[0]='Very low',[1]='Low',[2]='Medium',[3]='High'},visibleWhen=enabled('weather')}),
  {type='action',label='Reset gameplay defaults',method='ResetGeneral',tooltip='Restore the default camera zoom and weather settings.'},
 }},
}}
C.RegisterModule('gameplay',G,schema)
driver:RegisterEvent('PLAYER_LOGIN');driver:RegisterEvent('PLAYER_ENTERING_WORLD')
driver:SetScript('OnEvent',function(self,event,name)
 if event=='PLAYER_LOGIN'then G.ApplySettings()
 elseif event=='PLAYER_ENTERING_WORLD'then
  -- The client can reset the zoom limit as it enters the world.
  if not G.enteredWorld and active('camera')then applyCamera()end
  G.enteredWorld=true
  if active('weather')then scheduleWeather(applyWeather)else self:UnregisterEvent(event)end
 elseif event=='CVAR_UPDATE'then weatherCVarChanged(name)end
end)
end
