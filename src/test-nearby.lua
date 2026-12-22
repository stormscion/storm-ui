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
local E={CPA={RegisterModule=noop,SetPanelAppearance=noop,Font=noop},Settings=function()return cfg end,
 ModuleEnabled=function()return cfg.enabled end,ProgressBanners={Clear=noop,Show=function(_,kind,name)alerts[#alerts+1]=kind..' '..name end},
 AlertEffects={SoundOptions={},PlaySound=function(i)assert(i==1);sounds=sounds+1 end}}
local pvp=true
function UnitIsPVP()return pvp end
function IsQuestWatched()return true end
function api:UnregisterEvent(e)self.events[e]=nil end
function api:IsShown()return self.visible end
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
local function objective(id,name,count,kind,units)
 return {{ref={role='A',id=id,name=name,kind=kind or 'U',units=units},line={count=count},quest={watched=true},style='objective'}}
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
function GetNumQuestLogEntries()return 1 end
function GetQuestLogTitle()return 'Hunt' end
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
function UnitName()return 'Raven' end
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

E.QuestModel.NPCId=function(guid)return tonumber(guid:match('^(%d+):'))end
E.QuestModel.units={[2]=objective(2,'Boss',1),[6]=objective(6,'Shade',1),[7]=objective(7,'Wraith',1)}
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
now=101;N.Plate('Boss','2:b');checkAlerts(base+1)
now=102;N.Plate('Boss','2:c');checkAlerts(base+2,'Quest target Boss')
expire(132)
now=133;N.Plate('Boss','2:a');checkAlerts(base+2)
assert(list.visible and first.entry.time==133)
now=155;N.Plate('Boss');driver.scripts.OnUpdate(driver,1)
assert(list.visible and first.entry.time==155 and first.amount.text=='now')
expire(185)
now=399.999;N.Plate('Boss','2:a');checkAlerts(base+2)
now=400;N.Plate('Boss','2:a');checkAlerts(base+2)
now=402;N.Plate('Boss','2:c');checkAlerts(base+3,'Quest target Boss')
now=425;N.Plate('Boss','2:a');checkAlerts(base+3)
now=450;N.Plate('Boss');checkAlerts(base+3)
now=475;N.Plate('Boss','2:a');checkAlerts(base+3)
expire(505)
now=506;N.Plate('Boss','2:a');checkAlerts(base+4,'Quest target Boss')
now=509;N.Plate('Boss','2:b');checkAlerts(base+5,'Quest target Boss')

local mouseoverName,mouseoverGUID='Shade','6:a'
function UnitExists()return true end
function UnitIsDeadOrGhost()return false end
function UnitIsUnit()return false end
function UnitIsPlayer()return false end
function UnitClassification()return 'normal' end
function UnitName()return mouseoverName end
function UnitGUID()return mouseoverGUID end
function UnitLevel()return 40 end
now=520;N.Plate('Shade');checkAlerts(base+6,'Quest target Shade')
expire(550)
now=551;N.Plate('Shade','');checkAlerts(base+6)
assert(first.entry.time==551)
now=555;event('UPDATE_MOUSEOVER_UNIT');checkAlerts(base+6)
assert(first.entry.time==555 and first.entry.level==40)
now=557;N.Plate('Shade','6:b');checkAlerts(base+7,'Quest target Shade')
expire(587)
now=820;event('UPDATE_MOUSEOVER_UNIT');checkAlerts(base+8,'Quest target Shade')
now=824;N.Plate('Shade');checkAlerts(base+8)
expire(854)
now=855;N.Plate('Shade');checkAlerts(base+8)

now=900;N.Plate('Wraith');checkAlerts(base+9,'Quest target Wraith')
expire(930)
now=931;N.Plate('Wraith');checkAlerts(base+9)
expire(961)
now=1200;N.Plate('Wraith');checkAlerts(base+10,'Quest target Wraith')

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
print('PASS: Nearby alerts, quest spawn and name cooldowns, global throttle, sighting refresh and expiry, preview, instance and module gates')
