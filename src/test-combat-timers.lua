local fixture=dofile('test-storm-gear-rack-fixture.lua')
local E=fixture.E
local F=getmetatable(UIParent).__index
function F:SetWordWrap()end
function F:SetMinMaxValues()end
function F:SetStatusBarColor(...)self.tint={...}end
function F:SetStatusBarTexture(texture)self.barTexture=texture end
function F:SetValue(value)self.value=value end
function F:SetCooldown(start,duration)self.duration=duration end
function F:GetScale()return self.scale or 1 end
function F:GetNumPoints()return self.point and 1 or 0 end
function F:GetPoint()if self.point then return unpack(self.point)end end
GameTooltip={IsOwned=function()return false end}
function wipe(t)for k in pairs(t)do t[k]=nil end end
bit={band=function(a,b)assert(b==0x440);return a==0x548 and b or 0 end}
local units={player='me',target='A'}
function UnitGUID(unit)return units[unit]end
function UnitName(unit)return 'Mob '..units[unit]end
function UnitIsUnit(a,b)return units[a]and units[a]==units[b]end
function UnitCanAttack()return 1 end
local names={[5277]='Evasion',[14185]='Preparation',[172]='Corruption',[980]='Curse of Agony'}
function GetSpellInfo(id)return names[id],nil,'icon'..id end
local buffs,debuffs={},{}
function UnitBuff(unit,i)local row=buffs[units[unit]];if row and row[i]then return unpack(row[i])end end
function UnitDebuff(unit,i)local row=debuffs[units[unit]];if row and row[i]then return unpack(row[i])end end
local a={enabled=true}
function E.Settings()return a end
function E.ModuleEnabled()return a.enabled end
E.PlayerAuras={FormatDuration=function(s)return math.ceil(s)..'s'end}
E.CPA.schemas.auraTrackers={sections={}}
local before=#fixture.frames
dofile('epoch-mods-radial-school-data.lua')
dofile('epoch-mods-spell-school.lua')
assert(E.SpellStyle(172)==32 and E.SpellStyle(45438)==16)
assert(E.SpellSchoolTint(20)[2]==(.32+.78)/2 and not E.SpellSchoolTint(0))
dofile('cpa-combat-timers.lua')
local T=E.PlayerAuras.CombatTimers
T.Apply();assert(#fixture.frames==before)
local cfg=T.Settings()
assert(cfg.dots.schoolColors and cfg.buffs.schoolColors)
cfg.dots.mode=2;cfg.buffs.mode=2;cfg.cooldowns.mode=3
debuffs.A={{'Corruption','','icon',1,'Magic',18,28,'player',false,false,172},{'Curse','','icon',1,'Magic',20,30,'party1'}}
T.Apply()
local driver=fixture.frames[before+1]
local function tick()driver:Fire('OnUpdate',.1)end
local function event(...)driver:Fire('OnEvent',...);tick()end
local function log(kind,src,flag,dest,id)
 event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),kind,src,src,flag,dest,dest,0x548,id,names[id],1,'BUFF')
end
local dots=T.frames.dots
assert(dots.count==1 and dots.rows[1].title.text=='Corruption · Mob A')
assert(dots.rows[1].bar.tint[1]==.69 and dots.rows[1].borderColor[2]==.4)
fixture.clock=19;tick()
assert(dots.rows[1].time.text=='9s'and dots.rows[1].bar.value==.5)
units.target='B';event('PLAYER_TARGET_CHANGED')
assert(dots:IsShown()and dots.count==1)
event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),'SPELL_AURA_REFRESH','me','Me',0,'A','Mob A',0x548,172,'Corruption',32,'DEBUFF')
assert(dots.rows[1].time.text=='~18s')
event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),'SPELL_AURA_APPLIED','me','Me',0,'C','Mob C',0x548,980,'Curse of Agony',32,'DEBUFF')
assert(dots.count==1,'never invent an unobserved duration')
cfg.keep=false;T.Apply();assert(not dots:IsShown())
cfg.keep=true;T.Apply();assert(dots:IsShown())
log('SPELL_CAST_SUCCESS','friend',0,'B',5277)
assert(not T.frames.cooldowns)
log('SPELL_CAST_SUCCESS','B',0x548,'B',5277)
local cd=T.frames.cooldowns
assert(cd.count==1 and cd.rows[1].time.text=='~180s'and cd.rows[1].swipe.duration==180)
log('SPELL_AURA_APPLIED','B',0x548,'B',5277)
local buff=T.frames.buffs
assert(buff.rows[1].time.text=='~15s')
buffs.B={{'Evasion','','icon',1,'',12,26,'target'}}
event('UNIT_AURA','target')
assert(buff.rows[1].time.text=='7s'and buff.rows[1].bar.tint[1]==.9)
cfg.dots.schoolColors=false;T.Apply()
assert(dots.rows[1].bar.tint[1]==.52 and buff.rows[1].bar.tint[1]==.9)
cfg.dots.schoolColors=true;cfg.buffs.schoolColors=false;T.Apply()
assert(dots.rows[1].bar.tint[1]==.69 and buff.rows[1].bar.tint[1]==.79)
cfg.buffs.schoolColors=true
event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),'SPELL_AURA_APPLIED','B','B',0x548,'B','B',0x548,5277,'Evasion',16,'BUFF')
assert(buff.rows[1].bar.tint[1]==.36 and cd.rows[1].borderColor[1]==.23)
cfg.cooldowns.mode=2;T.Apply()
local oldBuff,oldDebuff=UnitBuff,UnitDebuff
UnitBuff=function()error('animation must not rescan buffs')end
UnitDebuff=function()error('animation must not rescan debuffs')end
for i=1,5 do
 local b,d,c=buff.rows[1].bar.value,dots.rows[1].bar.value,cd.rows[1].bar.value
 fixture.clock=19+i/120;driver:Fire('OnUpdate',1/120)
 assert(buff.rows[1].bar.value<b and dots.rows[1].bar.value<d and cd.rows[1].bar.value<c)
end
UnitBuff,UnitDebuff=oldBuff,oldDebuff
cfg.cooldowns.mode=3;T.Apply()
log('SPELL_AURA_REMOVED','B',0x548,'B',5277)
assert(not buff:IsShown()and cd:IsShown())
log('SPELL_CAST_SUCCESS','B',0x548,'B',14185)
assert(cd.count==1 and cd.rows[1].entry.name=='Preparation')
log('UNIT_DIED','A',0,'B')
assert(not cd:IsShown())
log('SPELL_AURA_REMOVED','me',0,'A',172)
assert(not dots:IsShown()and not driver:IsShown())
buffs.B=nil
cfg.names=2;cfg.time=false;cfg.icons=false
T.Preview(true)
assert(dots.count==3 and not dots.rows[1].time:IsShown()and not dots.rows[1].icon:IsShown())
assert(dots.rows[2].title.text=='CoA · Nyx')
T.Preview(false);assert(not dots:IsShown())
units.target='A';debuffs.A[1][7]=35
event('PLAYER_TARGET_CHANGED');assert(dots:IsShown())
fixture.clock=36;tick();assert(not dots:IsShown()and not driver:IsShown())
cfg.dots.mode=4;cfg.horizon=2;cfg.time=true
debuffs.A={{'Curse','','icon',1,'Magic',20,46,'player',false,false,980},
 {'Corruption','','icon',1,'Magic',18,46,'player',false,false,172}}
T.Apply()
assert(dots.rows[1].stem.color[1]==.69 and dots.rows[1].borderColor[1]==.69)
assert(dots.axis.span==30 and dots:GetWidth()==320 and dots.axis.depth==2)
local x=dots.rows[1].x
assert(dots.rows[2].x==x and dots.rows[2].lane==2 and dots.rows[2].stem:IsShown())
fixture.clock=44;tick()
assert(dots.rows[1].x<x and dots.rows[1].urgent and dots.rows[1].time.text=='2s')
local near=dots.rows[1].x
fixture.clock=44+1/60;driver:Fire('OnUpdate',1/60)
assert(dots.rows[1].x<near and dots.rows[2].lane==2,'timeline moves between text updates')
cfg.dots.mode=2;T.Apply()
assert(not dots.axis:IsShown()and not dots.rows[2].stem:IsShown()and dots:GetWidth()==206)
fixture.clock=47;tick()
event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),'SPELL_AURA_APPLIED','me','Me',0,'A','Mob A',0x548,999999,'Epoch Fire',4,'DEBUFF')
assert(not dots:IsShown(),'a school alone does not invent a timer')
debuffs.A={{'Epoch Fire','','icon',1,'Magic',6,53,'player',false,false,999999}}
cfg.dots.mode=3;event('UNIT_AURA','target')
assert(dots.rows[1].borderColor[2]==.32,'school survives a log event before the first aura scan')
cfg.dots.mode=2;fixture.clock=54;tick()
cfg.horizon=1;cfg.buffs.mode=4
local view=CreateFrame('Frame',nil,UIParent);view:SetSize(400,150)
assert(T.Embedded(view)=='Enemy buffs'and view.timerSample.axis:IsShown())
cfg.buffs.mode=2
assert(T.Embedded(view)=='My debuffs'and not view.timerSample.axis:IsShown())
cfg.buffs.mode=4
dofile('test-arrange-controls-fixture.lua')
E.Setup={active=true,moves={},ShowPreviewBack=function()end,Enabled=function(id)return id=='auras'end}
local S=E.Setup
dofile('epoch-mods-ui-controls.lua')
dofile('epoch-mods-combat-movers.lua')
dofile('epoch-mods-setup-preview.lua')
assert(S.Arrange('tracker_combatTimers'))
local dotHandle,cdHandle=S.handles[dots],S.handles[cd]
local axisHandle=S.handles[buff]
assert(axisHandle.getOption('width')==320 and buff.axis.span==60)
axisHandle.setOption('width',410);axisHandle.apply()
assert(buff:GetWidth()==410 and cfg.buffs.width==206)
assert(dotHandle and cdHandle and S.visibilityMenu.owner==dotHandle)
assert(cdHandle.getOption('iconSize')==31 and dotHandle.getOption('height')==18)
dotHandle.setOption('width',245);dotHandle.save(15,20,1.25);dotHandle.apply()
assert(dots:GetWidth()==245 and dots:GetScale()==1.25 and cfg.dots.x==-279 and cfg.dots.y==106)
assert(cfg.buffs.width==206 and cfg.cooldowns.scale==1)
cdHandle:Fire('OnMouseUp','LeftButton')
assert(S.visibilityMenu.owner==cdHandle and S.visibilityMenu.inputs.iconSize.box:IsShown())
cdHandle:Fire('OnMouseUp','RightButton')
assert(cfg.cooldowns.hidden)
S.ClearHandles();S.EndLayout()
assert(not dots:IsShown()and not cd:IsShown())
a.enabled=false;T.Apply();assert(not next(driver.events))
print('PASS: combat timer ownership, target changes, expiry, removal, hostile casts, reset, preview and sleep')
dofile('cpa-timer-sharing.lua')
local code=T.ExportLayout()
assert(not T.ChangeLayout(code))
S.active=false
local parsed,summary=T.ParseLayout(code)
assert(parsed.dots.width==245 and parsed.dots.scale==1.25 and summary:find('My debuffs'))
assert(not parsed.dots.schoolColors and not parsed.buffs.hidden)
for _,bad in ipairs({'',code..':1',code..':','SUI1::1',code:gsub('^SUI1:%d+','SUI1:9'),code..'()',string.rep('1',240)})do
 assert(not T.ChangeLayout(bad) and cfg.dots.width==245)
end
cfg.dots.width=315
local school=cfg.dots.schoolColors
assert(T.ChangeLayout(code) and cfg.dots.width==245 and cfg.dots.schoolColors==school)
cfg.dots.height=23
E.Profiles={activeName='Other'}
assert(not T.ChangeLayout(nil,true))
E.Profiles=nil
assert(T.ChangeLayout(nil,true)and cfg.dots.width==315 and cfg.dots.height==23)
assert(not T.ChangeLayout(nil,true))
local legacy=GetSpellInfo
GetSpellInfo=nil
C_Spell={GetSpellInfo=function(id)if id==1 then return {name='Test',iconID=123}end end}
local spell,_,icon=E.ReadSpellInfo(1)
assert(spell=='Test'and icon==123 and not E.ReadSpellInfo(2))
C_Spell=nil
assert(not E.ReadSpellInfo(1))
GetSpellInfo=legacy
local controls={}
function F:SetFocus()self.focus=true end
function F:HighlightText()self.selected=true end
E.CPA.SetPanelAppearance=function()end
E.ConfigWidgets={
 text=function(parent)return parent:CreateFontString()end,
 button=function(parent,label,_,click)
  local button=CreateFrame('Button',nil,parent)
  controls[label]=button;button:SetScript('OnClick',click);return button
 end,
 editBox=function(parent)controls.edit=CreateFrame('EditBox',nil,parent);return controls.edit end,
}
T.OpenSharing()
local edit=controls.edit
assert(edit.focus and edit.selected and not controls.Apply.enabled)
edit:SetText('SUI1:0');edit:Fire('OnTextChanged');assert(not controls.Apply.enabled)
edit:SetText(code);edit:Fire('OnTextChanged');assert(controls.Apply.enabled)
controls.Apply:Fire('OnClick');assert(cfg.dots.width==245)
T.OpenSharing()
assert(controls['Undo import'].enabled)
controls['Undo import']:Fire('OnClick');assert(cfg.dots.width==315)
local before=T.ParseLayout(code)
UIParent:SetSize(UIParent:GetWidth()*2,UIParent:GetHeight()*2)
local after=T.ParseLayout(code)
assert(after.dots.x==before.dots.x*2 and after.dots.y==before.dots.y*2)
print('PASS: timer layout validation, scoped undo and spell API fallbacks')
