-- One centered queue for quest, reputation and travel milestones.
do
local E=EpochModsStormscion
local B={};E.ProgressBanners=B
local driver=CreateFrame('Frame')
local frame,queue=nil,{}
local gold={.91,.72,.38}
local accents={player={1,.32,.27},stealth={1,.51,.18},rare={.77,.57,1},quest={.36,1,.58},watch={.33,.85,1}}
local fadeIn,hold,fadeOut=.20,4.35,.45
local questPreview
local questSample={kind='quest',heading='Quest complete',title='A New Beginning'}
local questSizeLimits={scale={50,175},width={120,640},height={44,120}}

B.NearbyColors=accents
B.QuestSizeLimits=questSizeLimits
local function questLayout()
 local layout=E.Settings('questing').completionBannerLayout
 return type(layout)=='table'and layout or nil
end
local function questSize(layout,key,default)
 local value=layout and tonumber(layout[key])
 if not value or value~=value then return default end
 local limits=questSizeLimits[key]
 return math.max(limits[1],math.min(limits[2],value))
end
local function gradient(parent,anchor,height,r,g,b,alpha)
 for _,side in ipairs({'LEFT','RIGHT'})do
  local region=parent:CreateTexture(nil,anchor and'ARTWORK'or'BACKGROUND')
  local inner=side=='LEFT'and'RIGHT'or'LEFT'
  region:SetTexture([[Interface\Buttons\WHITE8X8]])
  if anchor then
   parent.edges[#parent.edges+1]={region,side=='LEFT'}
   region:SetHeight(height)
   region:SetPoint(side,parent,anchor..side,0,0);region:SetPoint(inner,parent,anchor,0,0)
  else
   region:SetPoint('TOP'..side,parent,'TOP'..side,0,0);region:SetPoint('BOTTOM'..inner,parent,'BOTTOM',0,0)
  end
  if region.SetGradientAlpha then
   region:SetGradientAlpha('HORIZONTAL',r,g,b,side=='LEFT'and 0 or alpha,r,g,b,side=='LEFT'and alpha or 0)
  else region:SetVertexColor(r,g,b,alpha*.55)end
 end
end
local function defaultY()
 if E.FrameRectInUI then
  local _,_,_,top=E.FrameRectInUI(WatchFrame or QuestWatchFrame)
  if top then
   local uiTop=UIParent.GetTop and UIParent:GetTop()or UIParent:GetHeight()
   return top-uiTop
  end
 end
 return -math.min(218,UIParent:GetHeight()*.38)
end
local function paintBanner(frame,entry,layout)
 local accent=entry.kind=='nearby'and accents[entry.category]or gold
 local r,g,b=unpack(accent)
 frame.heading:SetTextColor(r,g,b)
 if accent==gold then frame.title:SetTextColor(1,.85,.56)
 else frame.title:SetTextColor(.55+.45*r,.55+.45*g,.55+.45*b)end
 for _,edge in ipairs(frame.edges)do
  local line,left=unpack(edge)
  if line.SetGradientAlpha then line:SetGradientAlpha('HORIZONTAL',r,g,b,left and 0 or .78,r,g,b,left and .78 or 0)
  else line:SetVertexColor(r,g,b,.43)end
 end
 local scale=questSize(layout,'scale',100)/100
 local width=math.max(23,math.min(questSize(layout,'width',286),(UIParent:GetWidth()-16)/scale))
 frame.heading:SetText(entry.heading)
 frame:SetScale(scale);frame:SetWidth(width)
 frame.title:SetWidth(width-22);frame.title:SetText(entry.title)
 local titleHeight=frame.title.GetStringHeight and frame.title:GetStringHeight()or 15
 local height=math.max(44,math.min(60,26+titleHeight))
 frame:SetHeight(math.max(height,questSize(layout,'height',height)))
 local x=layout and tonumber(layout.x)or 0
 local y=layout and tonumber(layout.y)or defaultY()
 frame:ClearAllPoints();frame:SetPoint('TOP',UIParent,'TOP',x/scale,y/scale)
end

local function createBanner(name)
 local frame=CreateFrame('Frame',name,UIParent)
 frame:SetFrameStrata('MEDIUM');frame:SetClampedToScreen(true);frame:EnableMouse(false)
 frame.edges={}
 gradient(frame,nil,nil,.04,.033,.027,.70)
 gradient(frame,'TOP',1.5,.86,.66,.33,.78)
 gradient(frame,'BOTTOM',1.5,.86,.66,.33,.78)
 local label=frame:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 label:SetPoint('TOP',frame,'TOP',0,-7);label:SetTextColor(.91,.72,.38)
 frame.heading=label
 frame.title=frame:CreateFontString(nil,'OVERLAY','GameFontNormal')
 frame.title:SetPoint('TOP',label,'BOTTOM',0,-4)
 frame.title:SetJustifyH('CENTER');frame.title:SetTextColor(1,.85,.56)
 if frame.title.SetMaxLines then frame.title:SetMaxLines(2)end
 if E.CPA.Font then E.CPA.Font(label,11,'OUTLINE');E.CPA.Font(frame.title,14,'OUTLINE')end
 frame:Hide()
 return frame
end

local playNext
local function animate(self)
 local elapsed=GetTime()-self.started
 local fadeStart=fadeIn+hold
 if E.ReducedMotion and E.ReducedMotion()then
  if elapsed>=fadeStart+fadeOut then playNext()elseif self:GetAlpha()~=1 then self:SetAlpha(1)end
 elseif elapsed<fadeIn then self:SetAlpha(elapsed/fadeIn)
 elseif elapsed>=fadeStart+fadeOut then playNext()
 elseif elapsed>=fadeStart then self:SetAlpha(1-(elapsed-fadeStart)/fadeOut)
 elseif self:GetAlpha()~=1 then self:SetAlpha(1)end
end
playNext=function()
 local entry=table.remove(queue,1)
 if not entry then frame.kind=nil;frame:SetScript('OnUpdate',nil);frame:Hide();return end
 frame.kind=entry.kind
 paintBanner(frame,entry,entry.kind=='quest'and questLayout()or nil)
 frame.started=GetTime();frame:SetAlpha(0);frame:Show();frame:SetScript('OnUpdate',animate)
end

function B.Warm()
 if frame then return end
 if InCombatLockdown()then driver:RegisterEvent('PLAYER_REGEN_ENABLED');return end
 frame=createBanner('StormUIProgressBanner')
 if #queue>0 then playNext()end
end

function B.PreviewQuest(show)
 if not show then if questPreview then questPreview:Hide()end;return end
 if InCombatLockdown()then return end
 if not questPreview then
  questPreview=createBanner()
  questPreview:SetFrameStrata('DIALOG')
 end
 paintBanner(questPreview,questSample,questLayout())
 questPreview:Show()
 return questPreview
end

function B.Show(kind,heading,title,category,identity)
 if kind~='nearby'and E.ClaimNotice and not E.ClaimNotice('banner',table.concat({kind or '',heading or '',title or '',category or '',identity or ''},'\031'),.6)then return end
 if #queue>=25 then
  if kind~='quest'then return end
  local remove
  for i,entry in ipairs(queue)do if entry.kind~='quest'then remove=i;break end end
  if not remove then return end
  table.remove(queue,remove)
 end
 queue[#queue+1]={kind=kind,heading=heading,title=title,category=category}
 B.Warm()
 if frame and not frame:IsShown()then playNext()end
end

function B.Clear(kind)
 for i=#queue,1,-1 do if queue[i].kind==kind then table.remove(queue,i)end end
 if frame and frame.kind==kind then playNext()end
 if #queue==0 and not frame then driver:UnregisterEvent('PLAYER_REGEN_ENABLED')end
end

-- Faction.dbc in Wrath and Epoch. Looking up these entries by ID also finds
-- standings inside collapsed reputation categories.
local factionIDs={
 21,46,47,54,59,67,68,69,70,72,76,81,83,86,87,92,93,169,270,289,349,369,469,470,471,
 509,510,529,530,549,550,551,569,570,571,574,576,577,589,609,630,729,730,749,809,889,890,
 891,892,909,910,911,922,930,932,933,934,935,936,941,942,946,947,948,949,952,967,970,978,
 980,989,990,1005,1011,1012,1015,1031,1037,1038,1050,1052,1064,1067,1068,1073,1077,1082,
 1085,1090,1091,1094,1097,1098,1104,1105,1106,1117,1118,1119,1124,1126,1136,1137,1154,
 1155,1156,1162,1167,1168,1169,1170,1171,1174,1175,1176,
}
local settings,reputation,flightPaths
local standings={}
local earned,seen={},{}
local gainPattern,genericGainPattern
local reputationDue,flightDue,mapOpened,flightAnnouncement
local function factionGainPattern(template)
 if type(template)~='string'or template==''then return end
 local pattern=template:gsub('%%%d+%$([ds])','%%%1')
 pattern=pattern:gsub('([%(%)%.%+%-%[%]%^%$%?%*])','%%%1')
 return '^'..pattern:gsub('%%([ds])',function(spec)return spec=='s'and '(.+)'or '%d+'end)
end
local function readStanding(notify,name,_,rank)
 if type(name)~='string'or name==''or type(rank)~='number'or rank<1 or seen[name]then return end
 seen[name]=true
 local previous=standings[name]
 standings[name]=rank
 local label=notify and earned[name]and previous and rank>previous and _G['FACTION_STANDING_LABEL'..rank]
 if label then B.Show('reputation','Reputation rank gained',name..' · '..label)end
end

local function readReputation(notify)
 -- A visible row wins if the two APIs briefly disagree about its standing.
 wipe(seen)
 if GetNumFactions and GetFactionInfo then
  for index=1,GetNumFactions()do readStanding(notify,GetFactionInfo(index))end
 end
 if GetFactionInfoByID then
  for _,id in ipairs(factionIDs)do readStanding(notify,GetFactionInfoByID(id))end
 end
 wipe(earned)
end

local function flightLocation()
 if NumTaxiNodes and TaxiNodeGetType and TaxiNodeName then
  for index=1,NumTaxiNodes()do
   if TaxiNodeGetType(index)=='CURRENT'then
    local name=TaxiNodeName(index)
    if name and name~=''then return name end
   end
  end
 end
end
local function finishFlight(location)
 flightDue=nil
 location=location or (GetSubZoneText and GetSubZoneText())
 if not location or location==''then location=GetRealZoneText and GetRealZoneText()end
 B.Show('flightPaths','Flight path learned',location or '')
end

local function stopUpdateIfIdle()
 if not reputationDue and not flightDue then driver:SetScript('OnUpdate',nil)end
end
local function update()
 local now=GetTime()
 if reputationDue and now>=reputationDue then reputationDue=nil;readReputation(true)end
 if flightDue and now>=flightDue then finishFlight()end
 stopUpdateIfIdle()
end
local function queueReputation()
 if reputationDue then return end
 reputationDue=GetTime()+.15
 driver:SetScript('OnUpdate',update)
end

function B.ApplySettings(cfg)
 local nextReputation,nextFlights=cfg.reputation~=false,cfg.flightPaths~=false
 local changedProfile=settings~=cfg
 if changedProfile or reputation~=nextReputation then
  wipe(standings);wipe(earned);wipe(seen);reputationDue=nil;B.Clear('reputation')
  if nextReputation then
   gainPattern=factionGainPattern(FACTION_STANDING_INCREASED)
   genericGainPattern=factionGainPattern(FACTION_STANDING_INCREASED_GENERIC)
   readReputation(false)
  end
  for _,event in ipairs({'UPDATE_FACTION','PLAYER_ENTERING_WORLD','CHAT_MSG_COMBAT_FACTION_CHANGE'})do
   if nextReputation then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
  end
 end
 if changedProfile or flightPaths~=nextFlights then
  flightDue,mapOpened,flightAnnouncement=nil,nil,nil;B.Clear('flightPaths')
  for _,event in ipairs({'UI_INFO_MESSAGE','CHAT_MSG_SYSTEM','TAXIMAP_OPENED'})do
   if nextFlights then driver:RegisterEvent(event)else driver:UnregisterEvent(event)end
  end
 end
 settings,reputation,flightPaths=cfg,nextReputation,nextFlights
 if reputation or flightPaths then B.Warm()end
 stopUpdateIfIdle()
end

driver:SetScript('OnEvent',function(_,event,first,second)
 if event=='PLAYER_REGEN_ENABLED'then driver:UnregisterEvent(event);B.Warm()
 elseif event=='PLAYER_ENTERING_WORLD'then reputationDue=nil;readReputation(false);stopUpdateIfIdle()
 elseif event=='UPDATE_FACTION'then queueReputation()
 elseif event=='CHAT_MSG_COMBAT_FACTION_CHANGE'then
  -- Login and roster refreshes also emit UPDATE_FACTION. A native gain
  -- for this faction distinguishes earned ranks from standings loading.
  local name=type(first)=='string'and (gainPattern and first:match(gainPattern)or genericGainPattern and first:match(genericGainPattern))
  if name then earned[name]=true;queueReputation()end
 elseif event=='TAXIMAP_OPENED'then
  mapOpened=GetTime()
  if flightDue then finishFlight(flightLocation());stopUpdateIfIdle()end
 else
  local message=type(first)=='string'and first or second
  if not message or message~=ERR_NEWTAXIPATH then return end
  local now=GetTime()
  if flightAnnouncement and now-flightAnnouncement<1 then return end
  flightAnnouncement=now
  if mapOpened and now-mapOpened<.5 then finishFlight(flightLocation());stopUpdateIfIdle()
  else flightDue=now+.4;driver:SetScript('OnUpdate',update)end
 end
end)
end
