-- The Reborn pull recorded successful interrupts at 9.123, 24.711, 45.004.
-- Cast starts in this fixture are synthetic. No elapsed-time predictor.
local now,zone,range,immune,start,finish,dead,cooldown=1,"Zul'Farrak",1,false,1,3,false,0
local events,notifications,clears={}, {}, {}
function GetTime()return now end
function GetInstanceInfo()return zone,'party'end
function UnitClass()return 'Rogue','ROGUE'end
function IsSpellKnown(id)return id==1769 end
function GetSpellInfo(id)assert(id==1769);return 'Kick'end
function UnitGUID()return 'focus-1'end
function UnitCanAttack()return 1 end
function UnitIsDeadOrGhost()return dead end
function UnitCastingInfo()
 if start then return 'Fireball',nil,nil,'icon',start*1000,finish*1000,nil,start,immune end
end
function IsUsableSpell()return true end
function IsSpellInRange()return range end
function GetSpellCooldown()return 1,cooldown,1 end
local focus,zf='NOTIFICATION_FOCUS_CAST','NOTIFICATION_ZF_CAST'
local cfg={}
local M={Notify=function(id,_,name)notifications[#notifications+1]={id,name}end,
 EventIsEnabled=function(id)return cfg[id]end,SpellIcon=function()return 'icon'end,
 ClearCue=function(id)clears[id]=(clears[id]or 0)+1 end,Wake=function()end}
EpochModsStormscion={CombatText=M}
dofile('epoch-mods-scroll-triggers.lua')
M.ConfigureCues(true,events)
assert(not next(events)and not M.CueEvent and not M.WatchDungeonCast)
cfg[focus],cfg[zf]=true,true
cooldown=1
M.ConfigureCues(true,events)
assert(events.PLAYER_FOCUS_CHANGED and M.FocusCheckAt and #notifications==0)
now=2;range=0;M.CueEvent('SPELL_UPDATE_COOLDOWN');assert(#notifications==0)
range=1;M.CheckFocusCast();M.CheckFocusCast()
assert(#notifications==1 and notifications[1][1]==focus)
M.CueEvent('UNIT_SPELLCAST_INTERRUPTED','focus');assert(not M.FocusCheckAt and clears[focus]==1)
immune=true;start=2;M.CueEvent('UNIT_SPELLCAST_START','focus');assert(#notifications==1)
immune=nil;range=nil;M.CheckFocusCast()
assert(#notifications==2 and notifications[2][2]:find('range?',1,true)and notifications[2][2]:find('interrupt?',1,true))
dead=true;M.CueEvent('PLAYER_DEAD');assert(not M.FocusCheckAt)
dead=false;start=nil
local function cast()M.WatchDungeonCast('boss',"Gahz'rilla",426719,'Freeze Solid')end
M.WatchDungeonCast('mob','Different mob',426719,'Freeze Solid')
assert(#notifications==2)
for i,t in ipairs({9.123,24.711,45.004})do
 now=t;cast();cast()
 assert(#notifications==i+2 and notifications[i+2][1]==zf)
end
M.CueEvent('PLAYER_REGEN_ENABLED');assert(not M.FocusCheckAt)
now=100;cast();assert(#notifications==6)
zone='Tanaris';M.CueEvent('ZONE_CHANGED_NEW_AREA');now=102;cast();assert(#notifications==6)
M.ConfigureCues(false,{})
assert(not M.FocusCheckAt and not M.CueEvent and not M.WatchDungeonCast)

-- Exercise both event orders through the real spell decoder and formatter.
local E=EpochModsStormscion
E.CPA={}
function wipe(t)for k in pairs(t)do t[k]=nil end end
bit={band=function(a,b)return a==b and a or 0 end}
function UnitGUID(unit)return unit=='player'and 'me'or unit=='focus'and 'boss'or nil end
function GetSpellInfo(id)return id==1769 and 'Kick'or 'Freeze Solid',nil,'icon'end
function UnitCastingInfo()return 'Freeze Solid',nil,nil,'icon',start*1000,finish*1000,nil,start,false end
assert(loadfile('epoch-mods-client.lua'))(nil,E)
dofile('epoch-mods-scroll-model.lua')
dofile('epoch-mods-scroll-events.lua')
dofile('epoch-mods-scroll-triggers.lua')
M=E.CombatText
local shown={}
function M.Display(text,_,style)shown[#shown+1]={text,style.cue};return true end
function M.ClearCue()end
function M.Wake()end
local options={events={},areas={notices={}},order={'notices'},hideSkills=true}
M.RebuildEvents(options)
assert(not M.EventIsEnabled(focus)and not M.EventIsEnabled(zf))
options.events[focus]={enabled=true};options.events[zf]={enabled=true}
M.RebuildEvents(options)
zone="Zul'Farrak";start=102;finish=105;range=1
M.ConfigureCues(true,{})
local function log(flags)
 M.OnCombatLog(now,'SPELL_CAST_START','boss',"Gahz'rilla",flags,nil,nil,0,426719,'Freeze Solid',16)
end
log(0x40)
assert(#shown==1 and shown[1][2]==focus and shown[1][1]:find('Freeze Solid',1,true))
M.CueEvent('UNIT_SPELLCAST_STOP','focus')
now=116;start=116;finish=119
log(0x10);assert(#shown==1)
log(0x40);M.CueEvent('UNIT_SPELLCAST_START','focus');M.CheckFocusCast()
assert(#shown==2 and shown[2][2]==zf and shown[2][1]:find('Freeze Solid',1,true))
M.ConfigureCues(false,{})
assert(not M.FocusCheckAt)
print('PASS: focus cast timing, missing range, immunity, teardown and event-only Zul’Farrak warnings')
