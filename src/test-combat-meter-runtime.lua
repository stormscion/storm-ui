local now=0
GetTime=function()return now end
time=function()return 1700000000+math.floor(now)end
date=function(format,value)return os.date(format,value or time())end
function wipe(t)for key in pairs(t)do t[key]=nil end end

local function eq(actual,expected)
 assert(actual==expected,('expected %s, got %s'):format(tostring(expected),tostring(actual)))
end
local function contains(text,part)
 assert(text and text:find(part,1,true),('expected %q in %q'):format(part,tostring(text)))
end
local function noop()end
local frames={}
local mouseOver
local supportEncounter,groupCombat=false,false
local methods={}
for _,name in ipairs({
 'SetBackdrop','SetBackdropColor','SetBackdropBorderColor','SetPoint','ClearAllPoints','EnableMouse',
 'EnableMouseWheel','SetJustifyH','SetJustifyV','SetAllPoints','SetTexture','SetTexCoord','SetVertexColor',
 'SetFrameLevel','SetMinMaxValues','SetStatusBarTexture','SetStatusBarColor','SetFrameStrata','SetClampedToScreen',
 'SetMovable','RegisterForDrag','SetGradientAlpha','SetOwner','SetTextColor',
})do methods[name]=noop end
function methods:SetScript(name,callback)self.scripts[name]=callback end
function methods:HookScript(name,callback)
 local previous=self.scripts[name]
 self.scripts[name]=function(...)
  if previous then previous(...)end
  callback(...)
 end
end
function methods:SetPoint(...)self.point={...}end
function methods:ClearAllPoints()self.point=nil end
function methods:EnableMouse(enabled)self.mouseEnabled=enabled end
function methods:RegisterEvent(event)
 if event:find('^ENCOUNTER_')and not supportEncounter then error('Unknown event '..event)end
 self.events[event]=true
end
function methods:UnregisterEvent(event)self.events[event]=nil end
function methods:UnregisterAllEvents()wipe(self.events)end
function methods:GetParent()return self.parent end
function methods:GetFrameLevel()return 1 end
function methods:GetWidth()return self.width or 0 end
function methods:GetHeight()return self.height or 0 end
function methods:SetSize(w,h)
 local changed=self.width~=w or self.height~=h
 self.width,self.height=w,h
 if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self,w,h)end
end
function methods:SetWidth(w)self:SetSize(w,self.height)end
function methods:SetHeight(h)self:SetSize(self.width,h)end
function methods:SetScale(scale)self.scale=scale end
function methods:SetAlpha(alpha)self.alpha=alpha end
function methods:GetAlpha()return self.alpha or 1 end
function methods:SetText(text)self.caption=text end
function methods:SetTexture(path)self.texture=path end
function methods:GetStringWidth()return #(self.caption or '')*5 end
function methods:SetValue(value)self.value=value end
function methods:IsShown()return self.shown end
function methods:Enable()self.disabled=false end
function methods:Disable()self.disabled=true end
function methods:Show()self.shown=true end
function methods:Hide()
 if not self.shown then return end
 self.shown=false
 if self.scripts.OnHide then self.scripts.OnHide(self)end
end
local function object(parent)
 return setmetatable({shown=true,parent=parent,scripts={},events={}},{__index=methods})
end
function MouseIsOver(frame)
 local target=mouseOver
 while target do
  if target==frame then return true end
  target=target:GetParent()
 end
 return false
end
function methods:CreateFontString()return object(self)end
function methods:CreateTexture()return object(self)end
function CreateFrame(_,name,parent)
 local f=object(parent)
 frames[#frames+1]=f
 if name then _G[name]=f end
 return f
end
UIParent=object()
GameTooltip=object()
GameTooltip.IsOwned=function(self,owner)return self.owner==owner end
GameTooltip.SetOwner=function(self,owner)self.owner=owner end
GameTooltip.ClearLines=function(self)self.lines={}end
GameTooltip.AddLine=function(self,line)self.lines[#self.lines+1]=line end
GameTooltip.AddDoubleLine=function(self,left,right)self:AddLine(left..' '..right)end

local units={player='P',party1='Q',pet='Pet'}
local names={player='Player',party1='Group member',pet='Pet'}
local zone='Citadel'
local party,raid=1,0
local classes={player='MAGE',party1='PRIEST'}
local partyLeader,raidLeader,raidAssistant=false,false,false
local readyStarts,readyStatus,markers,reports=0,{},{},{}
function GetNumRaidMembers()return raid end
function GetNumPartyMembers()return party end
function UnitGUID(unit)return units[unit]end
function UnitName(unit)return names[unit]end
function UnitClass(unit)return classes[unit]or 'MAGE',classes[unit]or 'MAGE' end
function UnitAffectingCombat()return groupCombat end
function InCombatLockdown()return false end
function GetInstanceInfo()return zone,'raid',1 end
function GetSpellInfo()return nil end
function IsPartyLeader()return partyLeader end
function IsRaidLeader()return raidLeader end
function IsRaidOfficer()return raidAssistant end
function DoReadyCheck()readyStarts=readyStarts+1 end
function GetReadyCheckStatus(unit)return readyStatus[unit]end
function GetRaidTargetIndex(unit)return markers[units[unit]]end
function SetRaidTarget(unit,index)markers[units[unit]]=index>0 and index or nil end
local markerTextures={}
function SetRaidTargetIconTexture(texture,index)markerTextures[index]=texture.texture end
function SendChatMessage(line,channel)reports[#reports+1]={line,channel}end

local cfg={enabled=true,width=210,readout=3,showShare=true}
local E={Profiles={RegisterDefaults=noop},GetUIFontPath=function()return 'font'end}
EpochModsStormscion=E
assert(loadfile('epoch-mods-client.lua'))(nil,E)
E.Settings=function()return cfg end
E.CPA={
 BarTextureNames={'Default'},defaults={},RegisterModule=noop,SetPanelAppearance=noop,RegisterEscapeWindow=noop,
 GradientBorder=noop,SetPanelBorderColor=noop,
 Font=noop,ApplyFont=noop,ResolveBarTexture=noop,Number=tostring,Get=function()return 1 end,
 Color=function(color)return unpack(color)end,
 MergeMissing=function(target,defaults)
  for key,value in pairs(defaults)do if target[key]==nil then target[key]=value end end
  return target
 end,
}
local menu
function E.ResourceChoiceMenu(anchor,entries,selected,choose)
 menu=object()
 menu.anchor,menu.entries,menu.selected,menu.choose=anchor,entries,selected,choose
 return menu
end
function E.HideChoiceMenu()
 if menu then menu.anchor=nil;menu:Hide()end
end
local function option(value)
 for _,entry in ipairs(menu.entries)do if entry.value==value then return entry end end
end
local function choose(value)
 local entry=assert(option(value),'missing menu option')
 assert(not entry.disabled and not entry.heading)
 E.HideChoiceMenu()
 menu.choose(value)
end
local function click(frame)
 assert(not frame.disabled)
 frame.scripts.OnClick(frame)
end

local function fire(event,...)
 for _,f in ipairs(frames)do
  if f.events[event]then f.scripts.OnEvent(f,event,...)end
 end
end
local function update(t)
 now=t
 for _,f in ipairs(frames)do
  if f.scripts.OnUpdate then f.scripts.OnUpdate(f,1)end
 end
end
local function log(event,source,dest,...)
 fire('COMBAT_LOG_EVENT_UNFILTERED',now,event,source,source,0,dest,dest,0,...)
end
function LoadAddOn(name)
 eq(name,'StormUICombatMeter')
 for _,component in ipairs({'model','inspect','view','runtime'})do dofile('epoch-mods-combat-meter-'..component..'.lua')end
 return true
end
dofile('epoch-mods-combat-meter-loader.lua')
dofile('epoch-mods-combat-meter-display.lua')
local legacy={name='Legacy',date='2025-03-01 23:45',duration=2,damage=18,healing=0,
 actors={P={guid='P',name='Player',damage=18,healing=0,overkill=0,overheal=0,petDamage=0,petHealing=0}}}
StormUICombatMeterHistory={legacy}
fire('PLAYER_LOGIN')
local M,L=E.CombatMeter,E.CombatMeterLoader
local view=M.view
assert(view:IsShown())
local emptyReview=M.OpenPullReview()
eq(emptyReview.summary.caption,'No pull available yet.')
assert(emptyReview.report.disabled and not emptyReview.rows[1]:IsShown())
emptyReview:Hide()
local preview=L.MakeView(UIParent)
L.PaintPreview(preview,cfg)
assert(preview.rows[1]:IsShown())
assert(preview.interrupts.icon)
update(0)

-- The minimum width can fit a short timer but needs the header for a longer one.
local function controlsShown(shown)
 for _,key in ipairs({'damage','healing','interrupts','scope','reset','options','collapse'})do
  eq(view[key]:IsShown(),shown)
 end
 eq(view.headerSummary:IsShown(),not shown)
end
local function moveHeaderPointer(target)
 mouseOver=target
 view.header.scripts.OnUpdate(view.header)
end
controlsShown(true)
local normalHeight=view:GetHeight()
function view.status:GetStringWidth()return math.min(methods.GetStringWidth(self),28)end
L.PaintHeader(view,'damage','pull',6000,false)
controlsShown(false)
eq(view.headerSummary.caption,'Damage · Current  100:00')
assert(not view.status:IsShown())
eq(view:GetHeight(),normalHeight)
moveHeaderPointer(view.header)
controlsShown(true)
moveHeaderPointer(view.scope)
controlsShown(true)
moveHeaderPointer(view.reset)
controlsShown(true)
moveHeaderPointer(view.rows[1])
controlsShown(false)
moveHeaderPointer(view.header)
click(view.scope)
moveHeaderPointer(nil)
controlsShown(true)
E.HideChoiceMenu()
M.Fade(0)
moveHeaderPointer(nil)
controlsShown(false)
view:SetWidth(280)
controlsShown(true)
assert(view.status:IsShown())
eq(view.status.caption,'100:00')
view:SetWidth(210)
controlsShown(false)
L.PaintHeader(view,'healing','session',6001,false)
eq(view.headerSummary.caption,'Healing · Session  100:01')
L.PaintHeader(view,'interrupts','total',6001,false)
eq(view.headerSummary.caption,'Interrupts · Total  100:01')
L.PaintHeader(view,'damage','history',6001,false)
eq(view.headerSummary.caption,'Damage · History  100:01')
L.PaintHeader(view,'damage','encounter',6001,false)
eq(view.headerSummary.caption,'Damage · Encounter  100:01')
function view.headerSummary:GetStringWidth()
 return self.caption:find(' ',1,true) and 200 or methods.GetStringWidth(self)
end
L.PaintHeader(view,'damage','pull',6001,false)
eq(view.headerSummary.caption,'100:01')
view.headerSummary.GetStringWidth=nil

cfg.headerOnHover=true
M.RefreshAppearance()
assert(not view.header:IsShown())
mouseOver=view.header
view.scripts.OnEnter(view)
M.Fade(0)
assert(view.header:IsShown())
controlsShown(true)
mouseOver=nil
view.scripts.OnLeave(view)
M.Fade(0)
assert(not view.header:IsShown())
cfg.headerOnHover=false
M.RefreshAppearance()
assert(view.header:IsShown())
L.PaintHeader(view,'damage','pull',83,false)
controlsShown(true)
eq(view.status.caption,'1:23')

log('SPELL_INTERRUPT','P','Boss',1766,'Kick',1,133,'Fireball',4)
click(view.interrupts)
update(1)
eq(view.rows[1].actor.guid,'P')
eq(view.rows[1].value.caption,'1  100%')
local row=view.rows[1]
row.scripts.OnEnter(row)
contains(table.concat(GameTooltip.lines,' '),'Kick → Fireball')
row.scripts.OnLeave(row)
row.scripts.OnMouseUp(row,'RightButton')
eq(M.details.summary.caption,'1 interrupt')
contains(M.details.rows[1].name.caption,'Kick → Fireball')
click(M.details.damage)
contains(M.details.summary.caption,'DPS')
click(M.details.interrupts)

-- Ordinary 3.3.5a combat closes only once and remains browsable after new pulls.
groupCombat=true
update(3)
eq(M.fighting,true)
log('SWING_DAMAGE','Boss','P',100,0,1,0,0,0)
for i=1,13 do log('SPELL_HEAL','Q','P',2061,'Flash Heal',2,i,0,0)end
now=4
log('SWING_DAMAGE','Boss','P',200,30,1,0,0,10,true)
log('UNIT_DIED',nil,'P')
now=5.1
log('UNIT_DIED',nil,'Q')
groupCombat=false
update(6.6)
eq(M.fighting,false)
eq(#M.encounters,1)
local archived=M.encounters[1]
eq(archived.interrupts,1)
eq(archived.healing,91)

click(view.scope)
contains(option(archived).label,'Pull')
choose(archived)
update(7)
eq(view.data,archived)
click(view.scope)
choose('recap')
local recap=M.recap
assert(recap:IsShown())
assert(not M.details:IsShown())
contains(recap.picker.text.caption,'Group member')
eq(recap.summary.caption,'No recent damage or healing was logged.')
click(recap.picker)
choose(archived.deaths[2])
contains(recap.picker.text.caption,'Player')
contains(recap.rows[1].note.caption,'30 overkill')
contains(recap.rows[1].note.caption,'10 absorbed')
contains(recap.rows[2].name.caption,'Flash Heal')
contains(recap.page.caption,'1–10 of 15')
recap.scripts.OnMouseWheel(recap,-20)
contains(recap.page.caption,'6–15 of 15')

click(view.scope)
choose(legacy)
update(8)
eq(view.data,legacy)
eq(view.rows[1].actor,nil)
eq(recap.picker.text.caption,'No deaths recorded')
assert(not recap.rows[1]:IsShown())
click(view.damage)
update(9)
eq(view.rows[1].actor.name,'Player')
click(view.scope)
choose('pull')
update(10)
click(view.healing)
update(11)
eq(view.rows[1].actor.guid,'Q')

-- The cap also releases a previously selected encounter when it ages out.
click(view.scope)
choose(archived)
for i=1,L.encounterLimit do
 now=12+i*4
 log('SWING_DAMAGE','P','Boss',i,0,1,0,0,0)
 update(now+3)
end
eq(#M.encounters,L.encounterLimit)
eq(view.data,M.pull)
assert(view.data~=archived)
click(view.reset)
update(now+.5)
eq(view.data,M.session)
eq(#M.history,2)
eq(M.history[1].interrupts,1)

-- Optional event registration, explicit result, missing end, zone switch, logout and re-enable.
cfg.enabled=false
L.ApplySettings()
assert(not view:IsShown())
assert(not recap:IsShown())
supportEncounter=true
cfg.enabled=true
L.ApplySettings()
assert(view:IsShown())
now=80
fire('ENCOUNTER_START',10,'Custom boss',1,10)
update(85)
eq(M.fighting,true)
fire('ENCOUNTER_END',10,'Custom boss',1,10,0)
eq(M.encounters[1].result,'Wipe')
eq(M.encounters[1].duration,5)
fire('ENCOUNTER_START',11,'Missing end',1,10)
update(116)
eq(M.fighting,false)
eq(M.encounters[1].result,'Incomplete')
fire('ENCOUNTER_START',12,'Different zone',1,10)
zone='Crypt'
fire('ZONE_CHANGED_NEW_AREA')
eq(M.encounters[1].result,'Incomplete')
eq(M.session.name,'Crypt')
now=117
log('SPELL_INTERRUPT','Pet','Boss',19647,'Spell Lock',32,133,'Fireball',4)
eq(M.pull.actors.P.petInterrupts,1)
fire('PLAYER_LOGOUT')
eq(M.session,nil)
eq(M.history[1].interrupts,1)
eq(M.encounters[1].interrupts,1)
eq(StormUICombatMeterHistory.encounters,M.encounters)
local head=M.encounters[1]
fire('PLAYER_LOGOUT')
eq(M.encounters[1],head)

-- Exercise the panels through the scope menu and the actual runtime event driver.
L.ApplySettings()
now=120
fire('ENCOUNTER_START',13,'Review boss',1,5)
log('SPELL_CAST_SUCCESS','Q','P',33206,'Pain Suppression',2)
log('SPELL_AURA_APPLIED','Q','P',33206,'Pain Suppression',2,'BUFF')
log('SPELL_CAST_SUCCESS','P',nil,45438,'Ice Block',4)
log('SPELL_DAMAGE','Boss','P',91,'Flame Blast',4,130,30,4,0,0,20)
log('SPELL_INTERRUPT','P','Boss',2139,'Counterspell',64,91,'Flame Blast',4)
log('SPELL_HEAL','Q','Q',2061,'Flash Heal',2,100,25,0)
log('SPELL_PERIODIC_HEAL','Q','Q',139,'Renew',2,20,nil,0)
now=121
log('UNIT_DIED',nil,'P')
now=122.05
log('UNIT_DIED',nil,'Q')
click(view.scope);choose('pull')
click(view.scope);choose('review')
local review=M.review
assert(review:IsShown())
contains(review.context.caption,'Review boss')
eq(review.tab,'summary')
contains(review.summary.caption,'In progress')
contains(review.summary.caption,'0:02')
contains(review.summary.caption,'2 observed deaths')
contains(review.hint.caption,zone)
contains(review.rows[1].status.caption,'100')
contains(review.rows[1].note.caption,'Flame Blast')
contains(review.rows[1].note.caption,'20 absorbed')
contains(review.rows[2].status.caption,'75% of known')
contains(review.rows[3].note.caption,'Counterspell → Flame Blast')
eq(review.rows[4].status.caption,'0 observed')
contains(review.rows[5].status.caption,'2 observed')
local function clickReviewRow(index)
 local row=review.rows[index]
 assert(row:IsShown()and row.mouseEnabled)
 row.scripts.OnMouseUp(row,'LeftButton')
end
clickReviewRow(7)
assert(recap:IsShown()and recap.back:IsShown())
contains(recap.picker.text.caption,'Player')
click(recap.back)
eq(review.tab,'summary')
clickReviewRow(3)
eq(review.tab,'timeline');eq(review.filter,'interrupt')
contains(review.rows[1].name.caption,'Counterspell → Flame Blast')
click(review.players)
eq(review.rows[1].name.caption,'Player')
contains(review.rows[1].note.caption,'Peak 100 from Flame Blast (Boss)')
click(review.timeline)
click(review.filterButton);choose('all')
eq(review.rows[1].note.caption,'Group member  •  Click for recap')
contains(review.rows[3].name.caption,'Counterspell → Flame Blast')
click(review.filterButton);choose('defensive')
eq(review.rows[1].name.caption,'Ice Block')
contains(review.rows[2].note.caption,'Group member → Player')
assert(not review.rows[3]:IsShown())
contains(review.hint.caption,'Observations may be incomplete')
log('SPELL_DISPEL','Q','P',527,'Dispel Magic',2,91,'Flame Blast',4,'DEBUFF')
log('SPELL_STOLEN','P','Boss',30449,'Spellsteal',64,123,'Arcane Ward',64,'BUFF')
update(122.1)
click(review.filterButton);choose('dispel')
eq(review.rows[1].name.caption,'Stole Arcane Ward')
eq(review.rows[1].note.caption,'Player → Boss')
eq(review.rows[1].status.caption,'0:02')
eq(review.rows[2].name.caption,'Dispelled Flame Blast')
click(review.healing)
contains(review.summary.caption,'75 effective')
contains(review.summary.caption,'25 overheal (25% of known healing)')
contains(review.hint.caption,'1 heal without a breakdown')
eq(review.rows[1].name.caption,'Group member')
click(review.timeline)
click(review.filterButton);choose('death')
review.rows[2].scripts.OnMouseUp(review.rows[2],'LeftButton')
assert(recap:IsShown()and not review:IsShown())
contains(recap.picker.text.caption,'Player')
contains(recap.rows[1].name.caption,'Flame Blast')
now=123
fire('ENCOUNTER_END',13,'Review boss',1,5,1)
local reviewed=M.encounters[1]
now=123.1
fire('ENCOUNTER_START',14,'Next pull',1,5)
update(123.2)
contains(recap.context.caption,'Review boss')
contains(recap.rows[1].name.caption,'Flame Blast')
click(recap.back)
eq(review.tab,'timeline');eq(review.filter,'death')
eq(review.data,reviewed)
click(review.overview)
contains(review.summary.caption,'Defeated')
contains(review.summary.caption,'0:03')
contains(review.rows[4].name.caption,'1 stolen')
contains(review.rows[4].note.caption,'Stole Arcane Ward')
fire('ENCOUNTER_END',14,'Next pull',1,5,0)
click(view.scope);choose(reviewed)
click(view.scope);choose('review')
contains(review.context.caption,'Defeated')
click(review.report);choose('PARTY')
eq(#reports,1)
eq(reports[1][2],'PARTY')
contains(reports[1][1],'2 deaths, 1 interrupt')
local priorPull={name='Prior pull',date=legacy.date,encounter=true,duration=2,actors={},deaths={},damage=0,healing=0}
M.encounters[#M.encounters]=priorPull
click(view.scope);choose(priorPull)
now=124
update(now)
contains(review.summary.caption,'Outcome unknown')
contains(review.summary.caption,'Death count unavailable')
eq(review.rows[2].status.caption,'Unavailable')
assert(review.report.disabled)
local olderReview={name='Earlier review',date=legacy.date,encounter=true,duration=2,actors={},deaths={},
 damage=0,healing=0,deathCount=0,interrupts=0,
 analysis={incoming={total=0,absorbed=0,unknownAbsorbs=0,spells={}},timeline={}}}
M.encounters[#M.encounters]=olderReview
click(view.scope);choose(olderReview)
update(125)
click(review.filterButton);choose('dispel')
contains(review.hint.caption,'data unavailable')
click(review.healing)
contains(review.summary.caption,'breakdown unavailable')

-- The pull picker can pin a pull independently of the meter's session or total.
click(view.scope);choose('total')
UIParent:SetSize(320,440)
click(view.scope);choose('review')
assert(review:GetWidth()*review.scale<=UIParent:GetWidth()-16)
assert(review:GetHeight()*review.scale<=UIParent:GetHeight()-16)
eq(review.data,M.pull)
contains(review.summary.caption,'Wipe')
click(review.picker);choose(reviewed)
eq(review.data,reviewed)
click(view.scope);choose(olderReview)
update(125.3)
eq(review.data,reviewed)
assert(review.picker:GetWidth()<=review:GetWidth()-24)
local tabs={review.overview,review.incoming,review.players,review.timeline,review.healing}
local width=12+12
for _,tab in ipairs(tabs)do width=width+tab:GetWidth()end
assert(width+(#tabs-1)*4<=review:GetWidth())
assert(review.hint:GetWidth()<=review:GetWidth()-24)
eq(review.filterButton.point[4],-12)
assert(12+285+review.filterButton:GetWidth()<review:GetWidth()-12)
assert(review.report.point[4]<=-32)
for i,pull in ipairs(M.encounters)do if pull==reviewed then table.remove(M.encounters,i);break end end
M.Changed();update(125.6)
eq(review.data,olderReview)
assert(review.selection==nil)
UIParent:SetSize(1024,768)

click(view.scope);choose('tools')
local tools=M.tools
assert(tools:IsShown()and not review:IsShown())
eq(markerTextures[8],[[Interface\TargetingFrame\UI-RaidTargetingIcons]])
eq(tools.rows[1].name.caption,'Pain Suppression')
contains(tools.rows[1].status.caption,'Est. 2:55')
eq(tools.rows[2].name.caption,'Ice Block')
click(tools.filterButton);choose('personal')
eq(tools.rows[1].name.caption,'Ice Block')
assert(not tools.rows[2]:IsShown())
update(420)
eq(tools.rows[1].status.caption,'Estimate elapsed')
click(tools.filterButton);choose('support')
eq(tools.rows[1].name.caption,'Pain Suppression')
eq(tools.rows[1].status.caption,'Estimate elapsed')
local toolPaints=0
local paintTools=M.PaintTools
M.PaintTools=function(...)
 toolPaints=toolPaints+1
 return paintTools(...)
end
M.Changed();update(420.3)
M.Changed();update(420.7)
eq(toolPaints,0)

-- Party members can mark targets, with the target identity checked again on click.
units.target,names.target='A','Alpha'
fire('PLAYER_TARGET_CHANGED');update(421)
contains(tools.target.caption,'Alpha')
units.target,names.target='B','Beta'
click(tools.markers[8])
eq(markers.B,nil)
fire('PLAYER_TARGET_CHANGED');update(422)
click(tools.markers[8]);update(423)
eq(markers.B,8)
click(tools.clearMarker);update(424)
eq(markers.B,nil)

click(tools.readiness)
assert(tools.readyButton.disabled)
partyLeader=true
fire('PARTY_LEADER_CHANGED');update(425)
click(tools.readyButton)
eq(readyStarts,1)
assert(tools.readyButton.disabled)
M.BeginReadyCheck()
eq(readyStarts,1)
readyStatus.player='ready'
fire('READY_CHECK','Player',5)
update(426)
contains(tools.summary.caption,'1 ready')
contains(tools.summary.caption,'1 waiting')
fire('READY_CHECK_CONFIRM','party1',0)
fire('READY_CHECK_FINISHED')
update(427)
contains(tools.summary.caption,'1 not ready')
eq(tools.rows[1].status.caption,'Not ready')
contains(tools.hint.caption,'Check complete')
assert(not tools.readyButton.disabled)

-- A missing finish times out, and current raid authority is enforced on click.
fire('READY_CHECK','Someone',2)
update(430)
contains(tools.summary.caption,'1 no reply')
raid,party=2,0
units.raid1,units.raid2='P','Q'
names.raid1,names.raid2='Player','Group member'
classes.raid1,classes.raid2='MAGE','PRIEST'
fire('RAID_ROSTER_UPDATE');update(431)
assert(tools.readyButton.disabled and tools.markers[8].disabled)
raidAssistant=true
fire('RAID_ROSTER_UPDATE');update(432)
assert(not tools.readyButton.disabled and not tools.markers[8].disabled)
raidAssistant=false
click(tools.markers[8]);click(tools.readyButton)
eq(markers.B,nil)
eq(readyStarts,1)
raid=1
fire('RAID_ROSTER_UPDATE');update(433)
click(tools.defensive)
eq(M.roster.Q,nil)
contains(tools.summary.caption,'No matching defensive uses observed')
click(tools.filterButton);choose('all')
eq(tools.rows[1].name.caption,'Ice Block')
fire('PLAYER_ENTERING_WORLD');update(434)
eq(M.roster.P.defensives,nil)
assert(not tools.rows[1]:IsShown())
raid,party=0,1
fire('PARTY_MEMBERS_CHANGED')
click(tools.interrupts)
eq(tools.summary.caption,'Interrupt tracking is off.')
log('SPELL_CAST_SUCCESS','P','Boss',1767,'Kick',1)
eq(M.roster.P.interruptUses,nil)
cfg.trackInterruptUses=true
L.ApplySettings()
update(435)
eq(tools.rows[1].status.caption,'Unknown')
eq(tools.rows[2].status.caption,'Unknown')
log('SPELL_CAST_SUCCESS','P','Boss',1767,'Kick',1)
now=435.1
log('SPELL_INTERRUPT','P','Boss',1769,'Kick',1,91,'Flame Blast',4)
update(435.4)
eq(tools.rows[1].name.caption,'Kick')
contains(tools.rows[1].note.caption,'Use and interrupt observed')
eq(tools.rows[1].status.caption,'Est. 10s')
log('SPELL_MISSED','Pet','Boss',19647,'Spell Lock',32,'IMMUNE')
update(436)
eq(tools.rows[1].name.caption,'Spell Lock')
contains(tools.rows[1].note.caption,'Player (Pet)')
contains(tools.rows[1].note.caption,'Miss observed (immune)')
eq(tools.rows[1].status.caption,'Unknown')
units.pet='Replacement pet'
fire('UNIT_PET','player');update(437)
eq(tools.rows[1].name.caption,'Kick')
units.pet='Pet'
fire('UNIT_PET','player');update(438)
eq(tools.rows[1].name.caption,'Kick')
now=439
log('SPELL_INTERRUPT','Q','Boss',2139,'Counterspell',64,91,'Flame Blast',4)
update(439.2)
eq(tools.rows[1].name.caption,'Counterspell')
contains(tools.rows[1].note.caption,'Use unseen')
eq(tools.rows[1].status.caption,'Unknown')
units.party1,names.party1='New GUID','Group member'
fire('PARTY_MEMBERS_CHANGED');update(446)
eq(M.roster.Q,nil)
eq(tools.rows[1].name.caption,'Kick')
eq(tools.rows[1].status.caption,'Estimate elapsed')
eq(tools.rows[2].name.caption,'Group member')
eq(tools.rows[2].status.caption,'Unknown')
eq(#reports,1)
raid,party=2,0
fire('RAID_ROSTER_UPDATE');update(447)
eq(M.roster.P.interruptUses,nil)
contains(tools.summary.caption,'Join a party')
now=450
fire('ENCOUNTER_START',15,'Later pull',1,5)
eq(M.OpenPullReview(M.pull),review)
contains(review.summary.caption,'0:00')
update(452.2)
contains(review.summary.caption,'0:02')
log('UNIT_DIED',nil,'P')
now=453.3
log('UNIT_DIED',nil,'P')
now=454.4
log('UNIT_DIED',nil,'P')
update(454.5)
contains(review.summary.caption,'3 observed deaths')
clickReviewRow(8)
assert(recap:IsShown()and #recap.deaths==3)
click(recap.back)
assert(review:IsShown()and not recap:IsShown())
cfg.enabled=false
L.ApplySettings()
assert(not tools:IsShown()and not review:IsShown())
print('PASS: meter controls, legacy and archived review, raid tools, authorization and expiry')
