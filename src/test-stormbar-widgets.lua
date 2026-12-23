assert(_VERSION=='Lua 5.1')

local clock,locked,dirty=0,false,0
local function expect(actual,expected)
    assert(actual==expected,('expected %s, got %s'):format(tostring(expected),tostring(actual)))
end
function GetTime() return clock end
function InCombatLockdown() return locked end
local frames={}
function CreateFrame()
    local frame={events={}}
    function frame:RegisterEvent(event) self.events[event]=true end
    function frame:UnregisterEvent(event) self.events[event]=nil end
    function frame:SetScript(_,handler) self.OnEvent=handler end
    function frame:Fire(event,...)
        assert(self.events[event],event)
        self:OnEvent(event,...)
    end
    frames[#frames+1]=frame
    return frame
end
local function tooltip()
    local t={lines={}}
    function t:SetText(value) self.lines={};self.title=value end
    function t:AddLine(value) self.lines[#self.lines+1]=value end
    function t:AddDoubleLine(left,right) self:AddLine(left..'='..right) end
    function t:SetOwner(owner) self.owner=owner end
    function t:IsOwned(owner) return self.owner==owner end
    function t:Show() self.shown=true end
    function t:Hide() self.shown=false end
    return t
end
local function has(t,line)
    for _,actual in ipairs(t.lines) do if actual==line then return true end end
    return false
end
local configured=false
local bagCoin={}
function bagCoin:HookScript(event,handler) self[event]=handler end
function ContainerFrame_GenerateFrame() end
function hooksecurefunc(name,handler) expect(name,'ContainerFrame_GenerateFrame') end
ContainerFrame1={IsShown=function() return true end,GetID=function() return 0 end,GetName=function() return 'ContainerFrame1' end}
ContainerFrame1MoneyFrame={GetName=function() return 'ContainerFrame1MoneyFrame' end}
ContainerFrame1MoneyFrameGoldButton=bagCoin
GameTooltip=tooltip()
local db={enabled=true}
EpochModsStormscion={
    Settings=function(key) expect(key,'stormbar');return db end,
    Bags={ApplySettings=function() return 'applied' end,IsMarkedVendorJunk=function(id) return id==111 or id==113 end},
    CPA={Get=function() return configured end},
    ModuleEnabled=function() return configured end,
    TextDisplays={ParseLootMoney=function(message) return tonumber(message) or 0 end},
}
local E=EpochModsStormscion
local money=613945
function GetMoney() return money end
dofile('epoch-mods-bag-money.lua')
local driver=frames[1]
driver:Fire('PLAYER_LOGIN')
expect(bagCoin.OnEnter,nil)
clock=40
money=614245
driver:Fire('PLAYER_MONEY')
driver:Fire('CHAT_MSG_MONEY','225')
money=614145
driver:Fire('PLAYER_MONEY')
local amount,gained,spent,looted,seconds=E.MoneySession.Read()
expect(amount,money);expect(gained,300);expect(spent,100);expect(looted,225);expect(seconds,40)
configured=true
expect(E.Bags.ApplySettings(),'applied')
bagCoin:OnEnter()
assert(GameTooltip.shown and has(GameTooltip,'Net change=200 c'))
configured=false
E.Bags.ApplySettings()
assert(not GameTooltip.shown and driver.events.PLAYER_MONEY)

dofile('epoch-mods-stormbar-core.lua')
local B=E.StormBar
local originalWidgets,originalOrder=B.widgets,B.order
B.Dirty=function() dirty=dirty+1 end
dofile('epoch-mods-stormbar-widgets.lua')
assert(B.widgets==originalWidgets and B.order==originalOrder)
local ids={'bags','gold','gear','zone','performance','clock','menu','storm','durability','xp','reputation',
    'friends','guild','mail','quests','coords','character','spellbook','talents','achievements','questlog',
    'social','pvp','dungeonfinder','help','settings'}
local seen={}
for _,id in ipairs(B.order) do
    assert(not seen[id],id)
    seen[id]=true
end
for _,id in ipairs(ids) do
    local entry=B.widgets[id]
    assert(seen[id] and type(entry.name)=='string' and type(entry.icon)=='string' and type(entry.values)=='table',id)
    local path=B.Read({id=id})
    assert(type(path)=='string',id)
end
expect(#B.order,#ids)
assert(B.Read({id='divider'})==nil and B.Click({id='missing'})==nil)

local bar=B.NewBar('TOP','full')
db.bars={bar}
local function value(id,key) return select(2,B.Read({id=id,value=key})) end
local function card(id,key)
    local t=tooltip()
    B.Tooltip({id=id,value=key},t)
    assert(not t.owner and not t.shown,'tooltip ownership belongs to the caller')
    return t
end
local sizes={[0]=16,8,12}
local frees={[0]=6,4,11}
function GetContainerNumSlots(id) return sizes[id] or 0 end
function GetContainerNumFreeSlots(id) return frees[id],id==2 and 32 or 0 end
function GetBagName(id) return ({[0]='Backpack','Linen Bag','Herb Pouch'})[id] end
function ContainerIDToInventoryID(id) return 19+id end
function GetInventoryItemTexture(_,id) return id==20 and 'linen-bag-icon' end
function GetContainerItemLink(id,slot) return id==0 and slot<=3 and 'item:'..(slot+110) or nil end
function GetContainerItemInfo(_,slot) return 'icon',slot end
function GetItemInfo(link)
    if link=='item:111' then return 'Vendor trash',nil,nil,nil,nil,nil,nil,nil,nil,nil,20 end
end
function E.Bags.IsMarkedDestroyJunk(id) return id==112 end
expect(value('bags','freeTotal'),'10/24')
expect(value('bags','usedTotal'),'14/24')
expect(value('bags','percent'),'58%')
local w=bar.rows[1][1]
local path,primary,second,description=B.Read(w,bar)
expect(primary,'10');expect(second,'14/24');expect(description,'10 slots free')
w.value='usedTotal'
expect(select(3,B.Read(w,bar)),nil)
w.value,w.label,w.icon='free','Room',B.widgets.bags.icons[2][1]
path,primary,second,description=B.Read(w,bar)
expect(path,'linen-bag-icon');expect(description,'Room 10')
w.display,w.secondary='label','none'
expect(select(4,B.Read(w,bar)),'Room');expect(select(3,B.Read(w,bar)),nil)
w.display,w.secondary=nil,'usedTotal'
bar.dual=true;expect(select(3,B.Read(w,bar)),nil)
bar.dual=false;bar.edge='RIGHT';expect(select(3,B.Read(w,bar)),nil)
bar.edge='TOP';expect(select(3,B.Read(w,bar)),'14/24')
local bagTip=card('bags')
assert(has(bagTip,'Herb Pouch=11/12 specialty free') and has(bagTip,'Usable capacity=10/24 free'))
assert(has(bagTip,'Marked junk=6') and has(bagTip,'Known vendor value=20c') and has(bagTip,'Vendor price pending=3'))
expect(value('gold','exact'),'61g 41s 45c')
expect(value('gold','abbreviated'),'61g 41s')
expect(value('gold','gold'),'61g');expect(value('gold','session'),'+2s')
assert(has(card('gold'),'Loot per hour=20250 c'))
local net=-400
money=money+net;driver:Fire('PLAYER_MONEY')
expect(value('gold','session'),'-2s')
for _,id in ipairs({'gold','performance','xp','mail'}) do expect(B.Click({id=id}),false) end

local calls={}
local function record(key,arg) calls[#calls+1]={key,arg} end
bar.size='normal'
function ToggleBag(id) record('bag',id) end
function OpenAllBags() record('all bags') end
local bagTray=B.Tray(w)
expect(#bagTray,8)
expect(bagTray[3].label,'Herb Pouch · 11/12 free')
expect(bagTray[4].label,'Usable bags · 10/24 free')
expect(bagTray[5].label,'Specialty bags · 11/12 free')
expect(bagTray[7].label,'Known value · 20c')
bagTray[1].click();bagTray[3].click()
expect(calls[1][2],0);expect(calls[2][2],2)
bar.size='compact';expect(B.Tray(w),nil);bar.size='full'
B.Click(w);expect(calls[#calls][1],'all bags')
E.Bags.Unified={open=true,Close=function() record('close One Bag') end}
B.Click(w);expect(calls[#calls][1],'close One Bag')

local rack={minimapSet='Feral',queuedSet={name='Balance',previousSet='Feral'}}
E.GearRack=rack
E.GearRackRuntime={active=true,Data=function() return {sets={Feral={icon='feral-icon'}}} end}
function rack.AppendMinimapSets(entries)
    entries[1]={heading=true,label='Equipment sets'}
    entries[2]={value='gear:Feral',label='Feral',icon='feral-icon',selected=true}
    entries[3]={value='gear:Balance',label='Balance (queued)',icon='balance-icon'}
    entries[4]={value='gearCancel',label='Cancel queued swap'}
end
function rack.EquipMinimapSet(name) record('equip',name) end
function rack.CancelMinimapSet() record('cancel swap') end
local picked
function E.ResourceChoiceMenu(anchor,options,_,action) assert(anchor and options[3]);picked=action end
path,primary,second=B.Read({id='gear'},bar)
expect(path,'feral-icon');expect(primary,'Feral');expect(second,'Balance (queued)')
local gearTray=B.Tray({id='gear'})
expect(gearTray[1].label,'Feral (worn)')
gearTray[2].click();expect(calls[#calls][2],'Balance')
gearTray[3].click();expect(calls[#calls][1],'cancel swap')
B.Click({id='gear'},{});picked('gear:Feral');expect(calls[#calls][2],'Feral')

function ToggleGameMenu() error('StormBar invoked the protected Escape path') end
GameMenuFrame={IsShown=function(self)return self.visible end}
function ShowUIPanel(frame)assert(frame==GameMenuFrame);frame.visible=true;record('game menu') end
function HideUIPanel(frame)assert(frame==GameMenuFrame);frame.visible=false;record('close game menu') end
function ToggleCharacter(tab) record('character',tab) end
function ToggleSpellBook(tab) record('spellbook',tab) end
function TogglePVPFrame() record('pvp') end
function ToggleCalendar() record('calendar') end
function InterfaceOptionsFrame_Show() record('settings') end
TalentMicroButton={IsEnabled=function() return 0 end}
function ToggleTalentFrame() error('disabled native launcher invoked') end
function GetBindingKey(key) if key=='TOGGLECHARACTER0' then return 'C' end end
function GetBindingText(key,namespace) expect(namespace,'KEY_');return key end
local menuTray=B.Tray({id='menu'})
expect(#menuTray,4)
menuTray[1].click();expect(calls[#calls][2],'PaperDollFrame')
menuTray[2].click();expect(calls[#calls][2],'spell')
menuTray[3].click();expect(calls[#calls][1],'pvp')
menuTray[4].click();expect(calls[#calls][1],'settings')
assert(has(card('character'),'Binding=C') and has(card('talents'),'Shortcut unavailable'))
B.Click({id='talents'});B.Click({id='menu'})
expect(calls[#calls][1],'game menu')
B.Click({id='menu'});expect(calls[#calls][1],'close game menu')
assert(not GameMenuFrame:IsShown())
B.Click({id='clock'});expect(calls[#calls][1],'calendar')
locked=true
local actionCount=#calls
menuTray[1].click();B.Click({id='menu'});expect(#calls,actionCount)
assert(has(card('menu'),'Available after combat'))
B.Click(w);expect(calls[#calls][1],'close One Bag')
locked=false

local mapIndex,positionCalls=2,0
function GetRealZoneText() return 'Tanaris' end
function GetSubZoneText() return 'Gadgetzan' end
function GetCurrentMapContinent() return 1 end
function GetCurrentMapZone() return mapIndex end
function GetMapZones() return 'Durotar','Tanaris' end
function GetPlayerMapPosition(unit)
    expect(unit,'player');positionCalls=positionCalls+1;return .51234,.43218
end
function SetMapToCurrentZone() error('readout must preserve selected world map') end
function GetZonePVPInfo() return 'contested',nil,'Horde' end
expect(value('zone'),'Gadgetzan · Tanaris')
expect(select(3,B.Read({id='zone',value='both',secondary='subzone'},bar)),nil)
expect(select(2,B.Read({id='zone'},bar)),'Gadgetzan · Tanaris')
B.Sample({coords=true},clock)
expect(value('coords'),'51.2, 43.2')
assert(has(card('zone'),'Coordinates=51.23, 43.22') and has(card('zone'),'Territory=Contested · Horde'))
local oldPositionCalls=positionCalls
mapIndex=4;B.Sample({coords=true},clock+.25)
expect(value('coords'),nil);expect(positionCalls,oldPositionCalls)
function GetSubZoneText() return 'Tanaris' end
expect(value('zone'),'Tanaris');expect(select(3,B.Read({id='zone'},bar)),nil)
function GetInstanceInfo() return 'Naxxramas','raid',2,'25 Player' end
assert(has(card('zone'),'Instance=Naxxramas') and has(card('zone'),'Difficulty=25 Player'))
WorldMapFrame={}
QuestLogFrame={}
function ToggleFrame(frame) record('toggle',frame) end
B.Click({id='coords'});expect(calls[#calls][2],WorldMapFrame)
B.Click({id='quests'});expect(calls[#calls][2],QuestLogFrame)

local fpsCalls,netCalls,memoryCalls=0,0,0
local fps,latency,world,minute=60.2,84,nil,15
function GetFramerate() fpsCalls=fpsCalls+1;return fps end
function GetNetStats() netCalls=netCalls+1;return 2,1,latency,world end
function GetGameTime() return 18,minute end
function date(format) return format=='%H:%M' and '19:15' or 'Tuesday, 22 December 2026' end
function GetNumAddOns() return 7 end
function IsAddOnLoaded(id) return id<7 end
function GetAddOnInfo(id) return 'Addon'..id,'Addon '..id end
function UpdateAddOnMemoryUsage() memoryCalls=memoryCalls+1 end
function GetAddOnMemoryUsage(id) return id*1024 end
function E.OpenDiagnostics() record('diagnostics') end
local active={clock=true,performance=true}
local before=dirty
B.Sample(active,clock)
expect(dirty,before+2);expect(fpsCalls,1);expect(netCalls,1);expect(memoryCalls,0)
expect(value('performance'),'60 FPS · 84 ms')
expect(value('clock'),'19:15')
expect(select(3,B.Read({id='clock',value='realm'},bar)),'Realm')
local perfTip=card('performance')
assert(has(perfTip,'Latency=84 ms') and has(perfTip,'Addon memory=21.0 MiB'))
assert(has(perfTip,'Addon 6=6.0 MiB') and not has(perfTip,'Addon 1=1.0 MiB'))
assert(has(perfTip,'Diagnostics: /sui diagnostics'))
expect(memoryCalls,1);expect(value('performance','memory'),'21.0 MiB')
B.widgets.performance.pinAction.click();expect(calls[#calls][1],'diagnostics')
before=dirty
clock=41;B.Sample(active,clock)
expect(netCalls,1);expect(fpsCalls,2);expect(dirty,before)
clock=44;world=105;B.Sample(active,clock);expect(netCalls,1)
clock=45;B.Sample(active,clock);expect(netCalls,2);expect(value('performance','latency'),'105 ms')
assert(has(card('performance'),'Home latency=84 ms') and has(card('performance'),'World latency=105 ms'))
clock=54;card('performance');expect(memoryCalls,1)
clock=55;before=dirty;B.Sample(active,clock);assert(dirty>before)
expect(value('performance','memory'),'21.0 MiB');expect(memoryCalls,2)
before=dirty;minute=16;clock=56;B.Sample(active,clock)
expect(dirty,before+1);expect(value('clock','realm'),'18:16')
local oldNet,oldFPS=netCalls,fpsCalls
clock=80;B.Sample({},clock);expect(netCalls,oldNet);expect(fpsCalls,oldFPS)
B.Sample(active,clock);expect(netCalls,oldNet+1);expect(fpsCalls,oldFPS+1)

function GetInventoryItemDurability(slot)
    if slot==1 then return 17,20 end
    if slot==5 then return 25,50 end
end
INVTYPE_CHEST='Chest'
function CanMerchantRepair() return 1 end
function GetRepairAllCost() return 10127 end
MerchantFrame={IsShown=function() return true end}
expect(value('durability'),'50%')
assert(has(card('durability'),'Chest=50%') and has(card('durability'),'Repair estimate=1g 1s 27c'))
local level,current,maxXP=46,680,1000
function UnitLevel() return level end
function UnitXP() return current end
function UnitXPMax() return maxXP end
function GetXPExhaustion() return 230 end
function GetMaxPlayerLevel() return 60 end
FACTION_STANDING_LABEL5='Friendly'
function GetWatchedFactionInfo() return 'Gadgetzan',5,3000,9000,4800 end
function GetNumQuestLogEntries() return 4,3 end
function GetQuestLogTitle(i)
    if i==1 then return 'Tanaris',nil,nil,nil,true end
    if i==2 then return 'Ready',nil,nil,nil,false,nil,1 end
    if i==3 then return 'Failed',nil,nil,nil,false,nil,-1 end
    return 'Tracked',nil,nil,nil,false,nil,0
end
function GetNumQuestWatches() return 1 end
function GetQuestIndexForWatch() return 4 end
expect(value('xp'),'Level 46 · 68%')
assert(has(card('xp'),'Quests ready to hand in=1') and has(card('xp'),'Rested=230 XP'))
clock=140;level=47;current=100
assert(has(card('xp'),'Observed XP per hour=25200'))
level=60;maxXP=0
expect(value('xp'),'Gadgetzan · 30%')
expect(value('reputation','standing'),'Friendly')
expect(value('reputation','progress'),'30%')
expect(value('reputation'),'Gadgetzan · 30%')
assert(has(card('reputation'),'Points remaining=4200'))
expect(value('quests'),'3 in log, 1 ready')
assert(B.ReadProgress({id='quests'},{})==1/3)
assert(B.ReadProgress({id='durability'},{})==.5)
assert(B.widgets.bags.progress(8,20)==.6 and not B.widgets.bags.progress(0,0))
assert(B.widgets.reputation.progress('Goblin',3,-3000,0,-1500)==.5)
assert(B.widgets.reputation.progress('Town',8,42000,42000,42000)==1)
local questTip=card('quests')
assert(has(questTip,'Ready') and has(questTip,'Tracked') and not has(questTip,'Failed'))
function GetNumQuestLogEntries() return 2,3 end
expect(value('quests'),'3 in log, 1+ ready')
assert(B.ReadProgress({id='quests'},{})==nil,'a collapsed log is not a complete progress sample')
function GetNumQuestLogEntries() return 1,3 end
expect(value('quests'),'3 in log')
expect(value('quests','ready'),nil)
B.Click({id='reputation'});expect(calls[#calls][2],'ReputationFrame')

function GetNumFriends() return 2,1 end
function GetFriendInfo(i) if i==1 then return 'Adra',40,'Mage','Tanaris',true end end
function IsInGuild() return true end
function GetNumGuildMembers() return 1 end
function GetGuildRosterInfo() return 'Bel',nil,nil,45,'Rogue','Tanaris',nil,nil,1 end
function ToggleFriendsFrame(tab) record('friends',tab) end
expect(value('friends'),'1');expect(value('guild'),'1')
assert(has(card('friends'),'Adra=Level 40 · Mage · Tanaris'))
assert(has(card('guild'),'Bel=Level 45 · Rogue · Tanaris'))
function GetNumGuildMembers() return 1,0,1 end
expect(value('guild'),'1')
B.Click({id='friends'});expect(calls[#calls][2],1)
B.Click({id='guild'});expect(calls[#calls][2],3)
function IsInGuild() return false end
expect(value('guild'),nil);assert(has(card('guild'),'No guild'))
function HasNewMail() return 1 end
function GetLatestThreeSenders() return 'Auction House',nil,'Adra' end
expect(value('mail'),'Unread')
assert(has(card('mail'),'Auction House') and has(card('mail'),'Adra'))
function HasNewMail() return 0 end
expect(value('mail'),'No new mail')
do
    local messages={
        {'Mira','Supplies',10101,0,3,2,true},
        {'Auction House','Sold',20400,0,1,0,0},
        {'Suri','|Tbad|t\nRequest',0,1500,.4,1,1},
        {'Почта',string.rep('Ж',30),0,0,28,nil,false},
    }
    local reads=0
    function GetInboxNumItems()return #messages,#messages+2 end
    function GetInboxHeaderInfo(i)reads=reads+1;return nil,nil,unpack(messages[i],1,7)end
    function GetInboxText()error('hover must never open mail')end
    B.MailChanged('MAIL_SHOW')
    B.MailChanged('MAIL_INBOX_UPDATE')
    local tip=card('mail')
    local list=table.concat(tip.lines,'\n')
    assert(has(tip,'Inbox=4/6 loaded')and list:find('Unread · 2') and list:find('Read · 2'))
    assert(list:find('Sold')<list:find('Supplies')and list:find('1g 1s 1c')and list:find('COD 15s'))
    assert(list:find('INV_Misc_Bag_10:13:13|t 2')and list:find('<1d')and not list:find('|Tbad'))
    assert(list:find(string.rep('Ж',25)..'|r') and not list:find(string.rep('Ж',26)))
    messages[2][7]=1
    B.MailChanged('MAIL_INBOX_UPDATE')
    local _,count=B.widgets.mail.data()
    expect(count,'1+')
    B.MailChanged('MAIL_CLOSED')
    local before=reads
    B.MailChanged('MAIL_INBOX_UPDATE')
    assert(has(card('mail'),'Last mailbox visit=4/6 loaded')and reads==before)
    B.MailChanged('UPDATE_PENDING_MAIL')
    expect(value('mail'),'No new mail')
    for i=5,30 do messages[i]={'Seller',tostring(i),0,0,10,1,false}end
    B.MailChanged('MAIL_SHOW')
    tip=card('mail')
    assert(#tip.lines==12 and has(tip,'24 more at the mailbox'))
    messages={}
    GetInboxNumItems=function()return 0,0 end
    B.MailChanged('MAIL_INBOX_UPDATE')
    assert(has(card('mail'),'No new mail')and not table.concat(card('mail').lines):find('Supplies'))
    B.MailChanged('MAIL_CLOSED')
    GetInboxText,GetInboxHeaderInfo,GetInboxNumItems=nil,nil,nil
end
local queued,opened,scans=true,false,0
function LFG_Toggle()opened=true end
leaveQueueButton={IsShown=function()return queued end}
local function dungeonRow(name,label)
    _G[name..'_CheckButton']={GetChecked=function()return 1 end}
    _G[name..'Text']={GetText=function()return label end}
    return {GetName=function()return name end}
end
local a=dungeonRow('Dungeon_1','|cff00ff00Uldaman|r')
local b=dungeonRow('Dungeon_2','Deadmines')
DungeonListScrollFrameChildren={GetChildren=function()scans=scans+1;return a,b end}
LFG_ROLE='tankhealer'
clock=clock+2
expect(value('dungeonfinder'),'Tank/Healer · Deadmines +1')
expect(value('dungeonfinder','role'),'Tank/Healer')
expect(value('dungeonfinder','dungeon'),'Deadmines +1')
assert(has(card('dungeonfinder'),'Uldaman')and scans==1)
locked=false;B.Click({id='dungeonfinder'});assert(opened)
queued=false;clock=clock+2
assert(not value('dungeonfinder')and scans==1)
print('PASS: StormBar widgets, shared session, legacy actions, tooltips and sampling')
