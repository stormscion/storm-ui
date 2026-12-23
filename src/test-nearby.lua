local now,inside,alerts,sounds,driver=0,false,{},0
local cfg={enabled=true,sound=2,showList=true,watch='Mogor',ignore='Skip'}
local function noop()end
local api={}
local function frame()
 return setmetatable({events={},scripts={}}, {__index=function(_,k)return api[k]or noop end})
end
function api:RegisterEvent(e)self.events[e]=true end
function api:UnregisterAllEvents()self.events={}end
function api:SetScript(k,v)self.scripts[k]=v end
function api:Show()self.visible=true end
function api:Hide()self.visible=false end
function api:CreateTexture()return frame()end
function api:CreateFontString()return frame()end
UIParent=frame()
function api:SetScale(scale)self.actualScale=scale end
function api:GetScale()return rawget(self,'actualScale')or 1 end
function api:SetPoint(...)self.anchor={...}end
function api:GetPoint()return unpack(rawget(self,'anchor')or {})end
local buttons={}
function CreateFrame(kind)local f=frame();if kind=='Button'then buttons[#buttons+1]=f end;driver=driver or f;return f end
GameTooltip=frame()
RAID_CLASS_COLORS={}
function GetQuestDifficultyColor()return {r=1,g=1,b=0}end
function GetTime()return now end
function IsInInstance()return inside end
function wipe(t)for k in pairs(t)do t[k]=nil end end
bit={band=function(a,b)return a==b and a or 0 end}
local soundWorks=true
local character='Player'
EpochModsStormscionDB={}
function GetRealmName()return 'Realm'end
local E={CPA={RegisterModule=noop,SetPanelAppearance=noop,Font=noop},Settings=function()return cfg end,
 ModuleEnabled=function()return cfg.enabled end,ProgressBanners={Warm=noop,Clear=function()
  if StormUIProgressBanner.kind=='nearby'then StormUIProgressBanner:Hide()end
 end,Show=function(_,label,name,kind)
  StormUIProgressBanner.kind=kind and 'nearby';StormUIProgressBanner:Show();alerts[#alerts+1]=label..' '..name
 end},AlertEffects={SoundOptions={},PlaySound=function(i)
  assert(i==1);if soundWorks then sounds=sounds+1 end;return true,soundWorks
 end}}
function UnitName()return character end
local pvp=true
function UnitIsPVP()return pvp end
function IsQuestWatched()return true end
function api:UnregisterEvent(e)self.events[e]=nil end
function api:IsShown()return self.visible end
StormUIProgressBanner=frame()
function api:SetText(s)self.text=s end
function api:GetText()return self.text end
EpochModsStormscion=E
local accent={1,.5,.2}
E.ProgressBanners.NearbyColors=setmetatable({},{__index=function()return accent end})
E.CPA.modules={}
dofile('epoch-mods-display-core.lua')
driver=nil
E.PaintItemBorder=function(t)t.epochLootBorder={}end;E.SetItemBorderAlpha=noop
function api:SetAlpha(alpha)self.alpha=alpha end
dofile('epoch-mods-nearby.lua')
local N=E.Nearby
local function event(e,...)assert(driver.events[e],e);driver.scripts.OnEvent(driver,e,...)end
local function log(name,id)
 event('COMBAT_LOG_EVENT_UNFILTERED',now,'SPELL_CAST_SUCCESS','p',name,0x440,nil,nil,0,id)
end
event('PLAYER_LOGIN')
assert(N.active and N.CheckPlates()and not N.CheckPlates())
log('Skip');assert(#alerts==0)
log('Enemy');log('Enemy');assert(#alerts==1 and N.frame.visible==true)
local first=buttons[1]
assert(first.alpha==0 and first.scripts.OnUpdate)
now=.4;first.scripts.OnUpdate(first,.4);assert(first.flash.alpha>.30 and first.alpha==1)
now=1;first.scripts.OnUpdate(first,.6);assert(not first.scripts.OnUpdate and first.flash.alpha==0)
log('Enemy');assert(not first.scripts.OnUpdate)
log('Enemy',1784);log('Enemy',1784);assert(#alerts==2 and alerts[2]=='Stealth detected Enemy')
now=3;N.Plate('Mogor');assert(alerts[3]=='Watch list Mogor')
now=6;N.Plate('Sewer Beast',nil,'rares');assert(alerts[4]=='Rare creature Sewer Beast')
local function objective(id,name,count,kind,units,quest,slot)
 return {{ref={role='A',id=id,name=name,kind=kind or 'U',units=units},line={count=count,slot=slot},
  quest={id=quest or id,watched=true},style='objective'}}
end
E.QuestModel={NPCId=tonumber,units={[1]=objective(1,'Bandit',8),[2]=objective(2,'Boss',1),[3]=objective(30,'Token',1,'I','3'),[4]=objective(40,'Key',1,'I','4,5'),[5]=objective(5,'Witness',1)}}
E.QuestModel.units[5][1].observation=true
E.QuestData={Sources=function()return {{id=3,kind='U',name='Keymaster'}}end}
now=9
N.Plate('Bandit','1');N.Plate('Common','4');N.Plate('Witness','5');assert(#alerts==4)
N.Plate('Boss','2');assert(alerts[5]=='Quest target Boss')
now=12;N.Plate('Keymaster');assert(alerts[6]=='Quest target Keymaster'and sounds==6)
E.QuestModel.units={};now=32;driver.scripts.OnUpdate(driver,1)
assert(first.alpha>0 and first.alpha<1)
now=33;driver.scripts.OnUpdate(driver,1)
assert(N.frame.visible==true)
now=37;driver.scripts.OnUpdate(driver,1);assert(N.frame.visible==false and not driver.scripts.OnUpdate)
function GetNumQuestLogEntries()return 1,1 end
function GetQuestLogTitle()return 'Hunt',nil,nil,nil,false,false,false,nil,101 end
function GetNumQuestLeaderBoards()return 1 end
function GetQuestLogLeaderBoard()return 'Wolf slain: 0/1','monster' end
event('QUEST_LOG_UPDATE');N.Plate('Wolf');assert(alerts[7]=='Quest target Wolf')
inside=true;event('PLAYER_ENTERING_WORLD');assert(not N.active and not driver.events.COMBAT_LOG_EVENT_UNFILTERED and not N.frame.visible)
inside=false;cfg.enabled=false;event('PLAYER_ENTERING_WORLD');assert(not N.active)
N.Preview(true);assert(N.frame.visible)
local list=N.frame
local original=list.anchor
cfg.x,cfg.y,cfg.scale=-150,90,125
N.Preview(true)
assert(list.anchor[4]==-120 and list.anchor[5]==72 and list:GetScale()==1.25)
list.stormLayoutDragging=true
list:SetPoint('CENTER',UIParent,'CENTER',45,60)
N.Preview(true);assert(list.anchor[4]==45)
list.stormLayoutDragging=nil
-- Simulate ClearHandles restoring the old geometry before exiting Arrange.
list:SetPoint(unpack(original));list:SetScale(1)
N.StopPreview();assert(not N.frame.visible)
N.Preview(true)
assert(list.anchor[4]==-120 and list.anchor[5]==72 and list:GetScale()==1.25)
N.StopPreview()
cfg.watch='';cfg.enabled=true;pvp=false
local watching=false
function IsQuestWatched()return watching end
event('PLAYER_ENTERING_WORLD')
assert(not driver.events.COMBAT_LOG_EVENT_UNFILTERED)
pvp=true;event('UNIT_FLAGS','player');assert(driver.events.COMBAT_LOG_EVENT_UNFILTERED)
pvp=false;event('UNIT_FACTION','player');assert(not driver.events.COMBAT_LOG_EVENT_UNFILTERED)
watching=true;event('QUEST_LOG_UPDATE');driver.scripts.OnUpdate(driver,1)
assert(driver.events.COMBAT_LOG_EVENT_UNFILTERED)
watching=false;event('QUEST_LOG_UPDATE');driver.scripts.OnUpdate(driver,1)
assert(not driver.events.COMBAT_LOG_EVENT_UNFILTERED)
local controls,panel={},nil
E.CPA.SetArrangementPanelAppearance=noop
E.CPA.ConfigureArrangementPanel=function(f)panel=f end
E.CPA.ShowArrangementPanel=function(f)f:Show()end
function UnitName(unit)return unit=='player'and character or 'Raven'end
E.ConfigWidgets={button=function(_,text,_,click)
 local b=frame();b.click=click;controls[text]=controls[text]or b;return b end,
 text=frame,checkButton=frame,editBox=frame,tip=noop}
N.ToggleMenu();assert(panel.visible)
controls.Target.click();assert(cfg.watch=='Raven'and driver.events.COMBAT_LOG_EVENT_UNFILTERED)
controls.On.click();assert(not driver.events.COMBAT_LOG_EVENT_UNFILTERED)
controls.On.click();assert(driver.events.COMBAT_LOG_EVENT_UNFILTERED)
controls.Ignored.click();controls.Target.click()
assert(cfg.watch==''and cfg.ignore=='Skip, Raven')
controls.Remove.click();assert(cfg.ignore=='Skip')
N.ToggleMenu();assert(not panel.visible)

local logRows,collapsed,total={},false,nil
function GetNumQuestLogEntries()return collapsed and 1 or #logRows,total or #logRows end
function GetQuestLogTitle(i)
 if collapsed then return 'Hidden',nil,nil,nil,true,true end
 local row=logRows[i]
 if row then return 'Hunt',nil,nil,nil,false,false,row.done,nil,row.id end
end
function IsQuestWatched(i)return logRows[i].watched~=false end
function GetNumQuestLeaderBoards(i)return #logRows[i].lines end
function GetQuestLogLeaderBoard(slot,i)
 local row=logRows[i].lines[slot]
 return row[1],row[2],row[3]
end
local function logQuest(id,...)
 local row={id=id,lines={...}}
 logRows[#logRows+1]=row
 return row
end
local primary=logQuest(102,{'Boss slain: 0/1','monster'},{'Boss slain: 0/1','monster'})
logQuest(106,{'Shade slain: 0/1','monster'})
logQuest(107,{'Wraith slain: 0/1','monster'})
logQuest(108,{'Shade slain: 0/1','monster'})
local function model()
 E.QuestModel.units={[2]=objective(2,'Boss',1,nil,nil,102,1),[6]=objective(6,'Shade',1,nil,nil,106,1),
  [7]=objective(7,'Wraith',1,nil,nil,107,1),[8]=objective(8,'Shade',1,nil,nil,108,1)}
 local rows=E.QuestModel.units[2]
 rows[2]=objective(2,'Boss',1,nil,nil,102,2)[1]
end
E.QuestModel.NPCId=function(guid)return tonumber(guid:match('^(%d+):'))end
model()
N.ApplySettings()
local function expire(at)
 now=at;driver.scripts.OnUpdate(driver,1)
 assert(not list.visible and not driver.scripts.OnUpdate)
end
local function checkAlerts(count,last)
 assert(#alerts==count and sounds==count,('at %s expected %d alerts, got %d'):format(now,count,#alerts))
 if last then assert(alerts[count]==last)end
end
local base=#alerts
now=100;N.Plate('Boss','2:a');checkAlerts(base+1,'Quest target Boss')
local function saved()return EpochModsStormscionDB.nearbyQuestNotices[character..' - Realm']end
assert(saved()[102][1][2] and saved()[102][2][2])
local mouseoverName,mouseoverGUID='Boss','2:a'
function UnitExists()return true end
function UnitIsDeadOrGhost()return false end
function UnitIsUnit()return false end
function UnitIsPlayer()return false end
function UnitClassification()return 'normal' end
function UnitName(unit)return unit=='player'and character or mouseoverName end
function UnitGUID()return mouseoverGUID end
function UnitLevel()return 40 end
now=101;event('UPDATE_MOUSEOVER_UNIT');event('PLAYER_TARGET_CHANGED')
event('COMBAT_LOG_EVENT_UNFILTERED',now,'SWING_DAMAGE','2:a','Boss',0x800,nil,nil,0)
checkAlerts(base+1)
assert(first.entry.time==101 and first.entry.level==40)
expire(131)
now=460;N.Plate('Boss','2:b');checkAlerts(base+1)
assert(list.visible and first.entry.time==460 and first.amount.text=='now')
event('COMBAT_LOG_EVENT_UNFILTERED',now,'UNIT_DIED',nil,nil,0,'2:a','Boss',0x800)
assert(list.visible)
event('COMBAT_LOG_EVENT_UNFILTERED',now,'UNIT_DIED',nil,nil,0,'2:b','Boss',0x800)
assert(not list.visible)

-- Reload the Lua module against the same saved table, with the log initially incomplete.
collapsed=true;driver=nil;dofile('epoch-mods-nearby.lua');N=E.Nearby
event('PLAYER_LOGIN');assert(saved()[102])
collapsed=false;primary.watched=false;event('QUEST_LOG_UPDATE');N.Plate('Boss','2:c')
assert(not N.frame and saved()[102])
primary.watched=true;event('QUEST_WATCH_UPDATE');N.Plate('Boss','2:c');checkAlerts(base+1)
local beforeZone=logRows
logRows={};event('ZONE_CHANGED_NEW_AREA');event('PLAYER_ENTERING_WORLD');assert(saved()[102])
logRows=beforeZone;event('QUEST_LOG_UPDATE');N.Plate('Boss','2:c');checkAlerts(base+1)
character='Alt';now=463;event('PLAYER_ENTERING_WORLD');N.Plate('Boss','2:c');checkAlerts(base+2)
assert(saved()[102][1][2]);character='Player';event('PLAYER_ENTERING_WORLD')

-- Completion prunes just the finished objective, even while unwatched.
primary.lines[1]={'Boss slain: 1/1','monster',true};primary.watched=false
event('QUEST_LOG_UPDATE');driver.scripts.OnUpdate(driver,1)
assert(not saved()[102][1]and saved()[102][2][2])
primary.watched=true;event('QUEST_WATCH_UPDATE');N.Plate('Boss','2:c');checkAlerts(base+2)
-- Abandon, reaccept, then turn in the same quest.
table.remove(logRows,1);event('QUEST_LOG_UPDATE');N.Plate('Boss','2:c');assert(not saved()[102])
primary=logQuest(102,{'Boss slain: 0/1','monster'},{'Boss slain: 0/1','monster'})
now=470;event('QUEST_LOG_UPDATE');N.Plate('Boss','2:c');checkAlerts(base+3)
primary.done=true;event('QUEST_LOG_UPDATE');N.Plate('Boss','2:c');assert(not saved()[102])

-- Name-only matching and transfer are scoped to each objective. Known same-name IDs stay separate.
now=472;N.Plate('Shade','6:a');checkAlerts(base+4)
now=475;N.Plate(' shade ');checkAlerts(base+5)
assert(saved()[106][1][6] and not saved()[106][1].shade and saved()[108][1].shade)
now=478;N.Plate('Shade','8:b');checkAlerts(base+5)
assert(saved()[108][1][8]and not saved()[108][1].shade)
logQuest(109,{'Shade slain: 0/1','monster'})
E.QuestModel.units[8][2]=objective(8,'Shade',1,nil,nil,109,1)[1]
now=480;event('QUEST_LOG_UPDATE');N.Plate('Shade','8:c');checkAlerts(base+6)

-- Retry after throttling, disabled output, and failed playback with a busy banner.
now=481;N.Plate('Wraith','7:a');assert(not saved()[107]);checkAlerts(base+6)
now=483;cfg.toast,cfg.sound=false,1;N.Plate('Wraith','7:a');assert(not saved()[107]);checkAlerts(base+6)
cfg.toast,cfg.sound,soundWorks=true,2,false
StormUIProgressBanner.kind='quest';StormUIProgressBanner:Show()
N.Plate('Wraith','7:a');assert(not saved()[107]);checkAlerts(base+6)
now=484;StormUIProgressBanner:Hide();driver.scripts.OnUpdate(driver,1)
assert(saved()[107][1][7]and #alerts==base+7 and sounds==base+6)

-- The native quest log keeps one name fallback per objective even when the
-- optional model is unavailable. The first ID inherits it, the second can alert.
cfg.sound=1;E.QuestModel=nil
logQuest(110,{'Sentinel slain: 0/1','monster'})
now=486;event('QUEST_LOG_UPDATE');N.Plate('Sentinel');assert(#alerts==base+8)
now=490;N.Plate('Sentinel','0xF1300000AA000001');assert(#alerts==base+8)
now=492;N.Plate('Sentinel','0xF1300000AB000001');assert(#alerts==base+9)
assert(saved()[110][1][170]and saved()[110][1][171]and not saved()[110][1].sentinel)
now=495;event('QUEST_ACCEPTED',#logRows,110);N.Plate('Sentinel','0xF1300000AA000001')
assert(#alerts==base+10 and saved()[110][1][170]and not saved()[110][1][171])

local env=setmetatable({E={ApplyClassDefaults=noop,GearRack={Available=function()return true end}}}, {__index=_G})
setfenv(assert(loadfile('epoch-mods-setup-policy.lua')),env)()
for _,mode in ipairs({'basic','balanced','enhanced'})do
 local p=env.E.SetupPreset(mode)
 assert(p.stormbar.enabled==(mode=='enhanced'))
 local t=p.auras.combatTimers
 assert(t.dots.schoolColors and t.buffs.schoolColors and p.cooldowns.actionReadyFlash)
 assert(t.dots.mode==({basic=1,balanced=2,enhanced=4})[mode])
 assert(t.buffs.mode==(mode=='enhanced'and 2 or 1)and t.cooldowns.mode==(mode=='enhanced'and 3 or 1))
 assert(t.keep==(mode=='enhanced')and p.itemrack.enabled==(mode=='enhanced'))
 assert((p.bags.unified.categories==true)==(mode=='enhanced'))
 assert(p.nameplates.npTankThreat==(mode=='basic'and 1 or 2))
 assert(p.nearby.enabled==(mode~='basic')and p.playerframe.targetRange==(mode~='basic'))
 assert(p.nearby.showList==(mode=='enhanced')and (p.nearby.sound>1)==(mode=='enhanced'))
end
print('PASS: Nearby alerts, persisted quest objective and NPC notices, sighting refresh and expiry, preview, instance and module gates')
