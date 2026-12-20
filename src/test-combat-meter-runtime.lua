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
local supportEncounter,groupCombat=false,false
local methods={}
for _,name in ipairs({
 'SetBackdrop','SetBackdropColor','SetBackdropBorderColor','SetPoint','ClearAllPoints','EnableMouse',
 'EnableMouseWheel','SetJustifyH','SetJustifyV','SetAllPoints','SetTexture','SetTexCoord','SetVertexColor',
 'SetFrameLevel','SetMinMaxValues','SetStatusBarTexture','SetStatusBarColor','SetFrameStrata','SetClampedToScreen',
 'SetMovable','RegisterForDrag','SetGradientAlpha','SetOwner','SetTextColor',
})do methods[name]=noop end
function methods:SetScript(name,callback)self.scripts[name]=callback end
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
function methods:SetSize(w,h)self.width,self.height=w,h end
function methods:SetWidth(w)self.width=w end
function methods:SetHeight(h)self.height=h end
function methods:SetScale(scale)self.scale=scale end
function methods:SetAlpha(alpha)self.alpha=alpha end
function methods:GetAlpha()return self.alpha or 1 end
function methods:SetText(text)self.caption=text end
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
local party=1
function GetNumRaidMembers()return 0 end
function GetNumPartyMembers()return party end
function UnitGUID(unit)return units[unit]end
function UnitName(unit)return names[unit]end
function UnitClass()return 'Mage','MAGE' end
function UnitAffectingCombat()return groupCombat end
function InCombatLockdown()return false end
function GetInstanceInfo()return zone,'raid',1 end
function GetSpellInfo()return nil end

local cfg={enabled=true,width=210,readout=3,showShare=true}
local E={Profiles={RegisterDefaults=noop},GetUIFontPath=function()return 'font'end}
EpochModsStormscion=E
E.Settings=function()return cfg end
E.CPA={
 BarTextureNames={'Default'},defaults={},RegisterModule=noop,SetPanelAppearance=noop,RegisterEscapeWindow=noop,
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
local preview=L.MakeView(UIParent)
L.PaintPreview(preview,cfg)
assert(preview.rows[1]:IsShown())
assert(preview.interrupts.icon)
update(0)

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
print('PASS: loader, meter controls, archived and legacy views, recap paging and encounter events')
