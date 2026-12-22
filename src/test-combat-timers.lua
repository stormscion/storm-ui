local fixture=dofile('test-storm-gear-rack-fixture.lua')
local E=fixture.E
local F=getmetatable(UIParent).__index
function F:SetWordWrap()end
function F:SetGradientAlpha(...)self.gradient={...}end
function F:SetTexCoord(...)self.texCoord={...}end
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
function GetBuildInfo()return '3.3.5','12340',nil,30300 end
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
assert(loadfile('epoch-mods-client.lua'))(nil,E)
dofile('cpa-combat-timers.lua')
local T=E.PlayerAuras.CombatTimers
T.Apply();assert(#fixture.frames==before)
local cfg=T.Settings()
local directionField
for _,field in ipairs(E.CPA.schemas.auraTrackers.sections[1].fields)do
 if field.key=='combatTimers.timelineUpwards'then directionField=field;break end
end
assert(directionField.type=='toggle'and directionField.default==false)
assert(cfg.outOfCombat==false)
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
assert(not T.frames.dots and not driver:IsShown(),'outside combat sleeps by default')
cfg.outOfCombat=true;T.Apply()
assert(T.frames.dots:IsShown()and driver:IsShown())
cfg.outOfCombat=false;T.Apply()
assert(not T.frames.dots:IsShown()and not driver:IsShown())
T.Preview(true);assert(T.frames.dots:IsShown())
T.Preview(false);assert(not T.frames.dots:IsShown())
local fighting=true
function UnitAffectingCombat()return fighting end
event('PLAYER_REGEN_DISABLED')
local dots=T.frames.dots
assert(dots.rows[1].alpha==0)
fixture.clock=10.07;tick()
assert(math.abs(dots.rows[1].alpha-.5)<.001,'bar fades in')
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
assert(not T.frames.cooldowns:IsShown())
log('SPELL_CAST_SUCCESS','B',0x548,'B',5277)
local cd=T.frames.cooldowns
assert(cd.rows[1].alpha==0)
fixture.clock=19.02;tick()
assert(cd.rows[1].alpha>0 and cd.rows[1].alpha<1,'icons animate between text updates')
fixture.clock=19
assert(cd.count==1 and cd.rows[1].time.text=='~180s'and cd.rows[1].swipe.duration==180)
assert(cd.rows[1].icon.texture=='icon5277')
fighting=false;event('PLAYER_REGEN_ENABLED')
assert(not cd:IsShown()and not dots:IsShown()and not driver:IsShown())
fighting=true;event('PLAYER_REGEN_DISABLED')
assert(cd:IsShown()and cd.rows[1].entry.expires==199,'re-entry preserves the original cooldown')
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
fighting=false
cfg.dots.mode=4;cfg.outOfCombat=true;T.Apply()
assert(not dots:IsShown()and not driver:IsShown(),'empty timelines stay hidden outside combat')
assert(cfg.myBuffs==true)
do
 for _,id in ipairs({1850,9821,22842,22895,22896,5229,61336,2983,8696,11305})do
  buffs.me={{'Uncached rank '..id,'','icon',1,'',15,51,'player',false,false,id}}
  event('UNIT_AURA','player')
  assert(dots:IsShown()and dots.count==1 and dots.rows[1].entry.personal,'Missing personal buff '..id)
 end
 buffs.me=nil;event('UNIT_AURA','player')
 assert(not dots:IsShown(),'Removing the last short buff hides the timeline')
end
buffs.me={{'Barkskin','','bark',1,'Magic',12,48,'player',false,false,22812},
 {'Passive','','passive',1,'',0,0,'player',false,false,123},
 {'Routine buff','','minor',1,'',10,46,'player',false,false,777777},
 {'Evasion','','long',1,'',900,55,'player',false,false,5277}}
cfg.keep=false;units.target=nil
event('UNIT_AURA','player')
assert(dots:IsShown()and dots.count==1 and dots.rows[1].entry.personal)
assert(dots.rows[1].entry.unit=='You'and dots.rows[1].stem.color[2]==.80)
buffs.me[1][7]=49;event('UNIT_AURA','player')
assert(dots.count==1 and dots.rows[1].entry.expires==49)
cfg.cooldowns.mode=4;T.Apply()
assert(not cd:IsShown(),'show personal buffs only once')
cfg.dots.mode=1;cfg.buffs.mode=1;T.Apply()
assert(cd:IsShown()and cd.count==1 and cd.rows[1].entry.personal)
cfg.myBuffs=false;T.Apply()
assert(not cd:IsShown()and not driver.events.UNIT_AURA)
cfg.myBuffs=true;cfg.dots.mode=4;cfg.buffs.mode=2;cfg.cooldowns.mode=3
units.target='A';cfg.keep=true;T.Apply()
assert(dots:IsShown()and dots.count==1)
E.PlayerAuras.Trackers={Settings=function()return {procs={enabled=true}}end,
 ClassItems=function()return {{id=777777},{id=888888,enabled=false}}end}
buffs.me[1]={'Disabled proc','','disabled',1,'',10,46,'player',false,false,888888}
T.Apply()
assert(dots.count==1 and dots.rows[1].entry.spell==777777,'only enabled short procs qualify')
E.PlayerAuras.Trackers=nil;T.Apply()
assert(not dots:IsShown(),'long buffs and routine short buffs leave no idle scale')
buffs.me={{'Barkskin','','bark',1,'Magic',12,48,'player',false,false,22812}}
event('UNIT_AURA','player');assert(dots:IsShown())
buffs.me=nil;event('UNIT_AURA','player')
assert(not dots:IsShown()and not driver:IsShown(),'dispelling the last buff hides the timeline')
debuffs.A[1][7]=37;event('UNIT_AURA','target')
assert(dots:IsShown()and dots.axis:IsShown()and dots.count==1,'active timeline outside combat')
fixture.clock=37;tick()
assert(not dots:IsShown()and not driver:IsShown(),'hide the scale when the last timer expires')
cfg.outOfCombat=false;T.Apply()
assert(not dots:IsShown())
fighting=true
cfg.dots.mode=4;cfg.horizon=2;cfg.time=true
debuffs.A={{'Curse','','icon',1,'Magic',20,46,'player',false,false,980},
 {'Corruption','','icon',1,'Magic',18,46,'player',false,false,172}}
T.Apply()
assert(dots.rows[1].stem.color[1]==.69 and dots.rows[1].borderColor[1]==.69)
assert(dots.axis.span==30 and dots:GetWidth()==320 and dots.axis.depth==2)
do
 local axis=dots.axis
 local normalHeight=dots:GetHeight()
 local row=dots.rows[1]
 local x,y=row.point[4],row.point[5]
 assert(cfg.timelineAuras==1 and not cfg.minimalTimeline and not cfg.timelineUpwards)
 assert(axis.ticks[1].texCoord[3]==0 and axis.ticks[1].texCoord[4]==1)
 cfg.timelineUpwards=true;T.Apply()
 assert(dots.point[1]=='BOTTOMLEFT'and dots.point[4]==cfg.dots.x and dots.point[5]==cfg.dots.y)
 assert(axis.point[1]=='BOTTOMLEFT'and axis.line.point[1]=='BOTTOMLEFT'and axis.line.point[5]==17)
 assert(axis.ticks[1].point[1]=='BOTTOM'and axis.ticks[1].texCoord[3]==1 and axis.ticks[1].texCoord[4]==0)
 assert(axis.labels[1].point[1]=='TOP'and axis.labels[1].point[3]=='BOTTOM')
 assert(row.point[1]=='BOTTOM'and row.point[4]==x and row.point[5]==-y)
 assert(row.stem.point[1]=='TOP'and row.stem.point[3]=='BOTTOM'and row.title.point[5]==-y+axis.size/2)
 assert(dots.rows[2].point[5]>row.point[5] and dots:GetHeight()==normalHeight)
 buffs.me={{'Barkskin','','bark',1,'Magic',12,39,'player',false,false,22812}}
 cfg.minimalTimeline=true;T.Apply()
 assert(dots.count==3 and dots.axis.depth==2 and dots:GetHeight()<normalHeight)
 assert(dots:GetWidth()==220 and dots.axis.size==22 and dots.axis.gutter==0)
 assert(#axis.pins==3 and not axis.line:IsShown()and not axis.hot:IsShown())
 assert(axis.point[1]=='BOTTOMLEFT'and dots.rows[1].point[1]=='BOTTOM')
 for style=1,5 do
  cfg.pinStyle=style;T.Apply()
  for _,pin in ipairs(axis.pins)do
   assert(pin.art.texture:find('TimelinePin'..style..'.tga',1,true))
   assert(pin.art.texCoord[3]==1 and pin.art.texCoord[4]==0)
  end
 end
 assert(not axis.shade[1]:IsShown()and not axis.shade[2]:IsShown())
 assert(not dots.rows[1].stem:IsShown())
 for i,pin in ipairs(axis.pins)do
  assert(pin:IsShown()and pin:GetWidth()<pin:GetHeight()and pin:GetHeight()<=7)
  assert(pin.point[4]==axis.pad+(i-1)*(axis:GetWidth()/2-axis.pad))
 end
 cfg.timelineUpwards=false;T.Apply()
 assert(axis.point[1]=='TOPLEFT'and dots.rows[1].point[1]=='TOP')
 for _,pin in ipairs(axis.pins)do assert(pin.art.texCoord[3]==0 and pin.art.texCoord[4]==1)end
 for _,mark in pairs(axis.ticks)do assert(not mark:IsShown())end
 cfg.timelineBackground=false;T.Apply()
 assert(not axis.shade[1]:IsShown()and axis.pins[1]:IsShown())
 cfg.timelineBackground=true
 assert(dots.rows[1].entry.personal and dots.rows[1].lane==dots.rows[2].lane)
 for _,label in pairs(dots.axis.labels)do assert(not label:IsShown())end
 cfg.timelineAuras=2;T.Apply()
 assert(dots.count==1 and dots.rows[1].entry.personal and dots:IsShown())
 cfg.timelineAuras=3;T.Apply()
 assert(dots.count==2 and not dots.rows[1].entry.personal and not dots.rows[2].entry.personal)
 buffs.me=nil;cfg.timelineAuras=1;cfg.minimalTimeline=false;T.Apply()
 assert(dots:GetWidth()==320 and dots:GetHeight()==normalHeight and dots.axis.labels[1]:IsShown())
 assert(axis.line:IsShown()and axis.hot:IsShown()and dots.rows[1].stem:IsShown())
 assert(axis.ticks[1].point[1]=='TOP'and axis.ticks[1].texCoord[3]==0)
 for _,tick in pairs(axis.ticks)do
  if tick:IsShown()then assert(tick.texture:find('TimelinePin'..cfg.pinStyle..'.tga',1,true))end
 end
 for _,pin in ipairs(axis.pins)do assert(not pin:IsShown())end
end
local shade=dots.axis.shade
assert(cfg.timelineBackground and shade[1]:IsShown()and shade[2]:IsShown())
assert(shade[1].gradient[5]==0 and shade[2].gradient[9]==0 and shade[1].gradient[9]==shade[2].gradient[5])
cfg.timelineBackground=false;T.Apply()
assert(not shade[1]:IsShown()and not shade[2]:IsShown()and dots.axis:IsShown())
cfg.timelineBackground=true;T.Apply()
assert(shade[1]:IsShown()and shade[2]:IsShown())
cfg.dots.timelineWidth,cfg.dots.scale=200,.5;T.Apply()
local positions={}
for _,tickMark in pairs(dots.axis.ticks)do
 if tickMark:IsShown()then positions[#positions+1]=tickMark.point[4]end
end
table.sort(positions)
for i=2,#positions do assert(positions[i]-positions[i-1]>=68,'small scales reserve space between labels')end
assert(positions[1]==dots.axis.pad and positions[#positions]==200-dots.axis.pad+dots.axis.gutter,'retain both timeline endpoints')
cfg.dots.timelineWidth,cfg.dots.scale=320,1;T.Apply()
local x=dots.rows[1].x
assert(dots.rows[2].x==x and dots.rows[2].lane==2 and dots.rows[2].stem:IsShown())
assert(dots.rows[1].title.text=='Mob A'and dots.rows[2].title.text=='')
do
 local previousFont,previousWidth,previousFit=F.GetFont,F.GetStringWidth,E.FitUnitName
 function F:GetFont()return 'test',11,''end
 function F:GetStringWidth()
  local clean=self:GetText():gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('[\128-\191]','')
  return #clean*6
 end
 dofile('epoch-mods-fonts.lua')
 local label=dots.rows[1].title
 assert(E.FitUnitName(label,'Tést',12)=='Té')
 assert(E.FitUnitName(label,'Southsea ...',60)=='Southsea')
 assert(E.FitUnitName(label,'|cff00ff00Southsea|r',24)=='|cff00ff00Sout|r')
 assert(E.FitUnitName(label,'Southsea',5)=='')
 local original=UnitName
 function UnitName()return 'Southsea Swashbuckler'end
 event('PLAYER_ENTERING_WORLD')
 assert(dots.rows[1].title.text=='Southsea Swa','use all 12 characters that fit with no ellipsis')
 UnitName=original
 F.GetFont,F.GetStringWidth,E.FitUnitName=previousFont,previousWidth,previousFit
 event('PLAYER_ENTERING_WORLD')
end
T.Preview(true)
assert(dots.rows[1].entry.personal and dots.rows[1].title.text=='You')
assert(dots.rows[2].lane>dots.rows[1].lane and dots.rows[2].title.text=='Vale')
assert(dots.rows[3].lane>dots.rows[2].lane and dots.rows[3].title.text=='Others')
assert(dots.rows[4].title.text=='')
assert(dots.rows[4].quantity.text=='×2')
cfg.targets=false;T.Apply()
assert(dots.axis.gutter==0 and dots.rows[1].title.text=='' and dots.rows[2].lane>dots.rows[1].lane)
cfg.targets=true;T.Preview(false)
do
 local function dot(expiry)return {{'Corruption','','icon',1,'Magic',18,expiry,'player',false,false,172}}end
 for _,id in ipairs({'B','C','D','E','F','G','H'})do
  units.mouseover=id;debuffs[id]=dot(id=='C'and 39 or 42)
  event('UPDATE_MOUSEOVER_UNIT')
 end
 units.mouseover=nil
 units.focus='B';event('PLAYER_FOCUS_CHANGED')
 assert(dots.count==4 and dots.rows[3].entry.guid=='B')
 local group=dots.rows[4]
 assert(group.entry.guid=='others'and group.entry.expires==39 and group.quantity.text=='×6')
 local oldTip,lines=GameTooltip,{}
 GameTooltip={IsOwned=function(self,row)return self.owner==row end,SetOwner=function(self,row)self.owner=row end,
  SetText=function()wipe(lines)end,Show=function()end,
  AddDoubleLine=function(_,unit,time)lines[#lines+1]=unit..time end}
 group:Fire('OnEnter')
 assert(#lines==6 and lines[1]=='Mob C2s')
 GameTooltip=oldTip
 cfg.dots.limit=2;T.Apply()
 assert(dots.count==2 and dots.rows[1].entry.guid=='A'and dots.rows[2].entry.guid=='A')
 cfg.dots.limit=12;cfg.multiTarget=1;T.Apply();assert(dots.count==2)
 cfg.multiTarget=3;T.Apply();assert(dots.count==9)
 cfg.multiTarget=2;units.target='D';event('PLAYER_TARGET_CHANGED')
 assert(dots.rows[1].entry.guid=='D'and dots.rows[2].entry.guid=='B')
 event('COMBAT_LOG_EVENT_UNFILTERED',GetTime(),'UNIT_DIED',nil,nil,0,'C','Mob C',0)
 assert(dots.rows[3].entry.expires==42 and dots.rows[3].quantity.text=='×5')
 units.focus=nil;units.target='A';cfg.dots.limit=6;event('PLAYER_ENTERING_WORLD')
 assert(dots.count==2 and not group:IsShown())
end
fixture.clock=44;tick()
assert(dots.rows[1].x<x and dots.rows[1].urgent and dots.rows[1].time.text=='2s')
local near=dots.rows[1].x
fixture.clock=44+1/60;driver:Fire('OnUpdate',1/60)
assert(dots.rows[1].x<near and dots.rows[2].lane==2,'timeline moves between text updates')
fixture.clock=45.89;tick()
assert(math.abs(dots.axis.alpha-.5)<.001 and dots.rows[1].alpha==dots.axis.alpha,'axis fades with final markers')
E.ReducedMotion=function()return true end;tick()
assert(dots.axis.alpha==1 and dots.rows[1].alpha==1)
E.ReducedMotion=nil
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
cfg.timelineUpwards=true
assert(T.Embedded(view)=='Enemy buffs'and view.timerSample.axis.point[1]=='BOTTOMLEFT')
assert(view.timerSample.rows[1].point[1]=='BOTTOM'and view.timerSample.axis.ticks[1].texCoord[3]==1)
cfg.timelineUpwards=false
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
axisHandle:Fire('OnMouseUp','LeftButton')
assert(S.visibilityMenu.owner==axisHandle and S.visibilityMenu.inputs.width.box:IsShown())
assert(S.visibilityMenu.choices.timelineAuras.button:IsShown()and S.visibilityMenu.toggles.minimalTimeline:IsShown())
local upwards=S.visibilityMenu.toggles.timelineUpwards
assert(upwards:IsShown()and upwards.label:GetText()=='Grow timeline upwards'and not upwards:GetChecked())
local changeDirection=upwards:GetScript('OnClick')
fixture.combat=true;changeDirection(true);fixture.combat=false
assert(not cfg.timelineUpwards,'layout controls respect the combat lock')
changeDirection(true)
assert(cfg.timelineUpwards and S.previewMoved and buff.axis.point[1]=='BOTTOMLEFT')
axisHandle.setOption('minimalTimeline',true);axisHandle.apply()
assert(axisHandle.getOption('width')==220 and axisHandle.getOption('iconSize')==22)
assert(buff.axis.pins[1].art.texCoord[3]==1 and buff.rows[1].point[1]=='BOTTOM')
changeDirection(false)
assert(not cfg.timelineUpwards and buff.axis.pins[1].art.texCoord[3]==0 and buff.rows[1].point[1]=='TOP')
axisHandle.setOption('width',245);axisHandle.setOption('timelineAuras',3);axisHandle.apply()
assert(buff:GetWidth()==245 and buff.count==0 and buff:IsShown())
axisHandle.setOption('timelineAuras',1);axisHandle.setOption('minimalTimeline',false);axisHandle.apply()
assert(buff:GetWidth()==410 and buff.count>0 and dotHandle.getOption('timelineAuras')==nil)
assert(cdHandle.getOption('iconSize')==31 and dotHandle.getOption('height')==18)
dotHandle.setOption('width',245);dotHandle.save(15,20,1.25);dotHandle.apply()
assert(dots:GetWidth()==245 and dots:GetScale()==1.25 and cfg.dots.x==-279 and cfg.dots.y==106)
assert(cfg.buffs.width==206 and cfg.cooldowns.scale==1)
cdHandle:Fire('OnMouseUp','LeftButton')
assert(S.visibilityMenu.owner==cdHandle and S.visibilityMenu.inputs.iconSize.box:IsShown())
assert(not upwards:IsShown()and not upwards.label:IsShown())
cdHandle:Fire('OnMouseUp','RightButton')
assert(cfg.cooldowns.hidden)
S.ClearHandles();S.EndLayout()
assert(not dots:IsShown()and not cd:IsShown())
a.enabled=false;T.Apply();assert(not next(driver.events))
print('PASS: combat timer lifecycle, normal and minimal timeline direction, preview and floating controls')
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
print('PASS: timer layout validation and scoped undo')

local questionMark=[[Interface\Icons\INV_Misc_QuestionMark]]
local function checkSpellFallback(api,previewName,spellIcon)
 GetBuildInfo,GetSpellInfo,C_Spell=nil,nil,api
 UnitDebuff,UnitBuff=nil,nil
 a={enabled=true}
 units.target='A'
 assert(loadfile('epoch-mods-client.lua'))(nil,E)
 dofile('cpa-combat-timers.lua')
 local timers=E.PlayerAuras.CombatTimers
 local settings=timers.Settings()
 settings.dots.mode,settings.buffs.mode,settings.cooldowns.mode=2,2,2
 local driverIndex=#fixture.frames+1
 timers.Preview(true)
 local driver=fixture.frames[driverIndex]
 local dot,buff,cd=timers.frames.dots,timers.frames.buffs,timers.frames.cooldowns
 assert(buff.rows[1].entry.name==previewName and buff.rows[1].icon.texture==spellIcon)
 timers.Preview(false)
 assert(not dot:IsShown()and not buff:IsShown()and not cd:IsShown())
 local function emit(kind,id,name)
  driver:Fire('OnEvent','COMBAT_LOG_EVENT_UNFILTERED',GetTime(),kind,'A','Mob A',0x548,'A','Mob A',0x548,id,name,1,'BUFF')
  driver:Fire('OnUpdate',.1)
 end
 -- A modern name can match a different rank. With no metadata, match the catalog ID.
 local id=api and 12345 or 5277
 emit('SPELL_CAST_SUCCESS',id,'Evasion')
 emit('SPELL_AURA_APPLIED',id,'Evasion')
 assert(cd:IsShown()and cd.rows[1].entry.name=='Evasion'and cd.rows[1].icon.texture==spellIcon)
 assert(buff:IsShown()and buff.rows[1].time.text=='~15s')
 UnitBuff=function(_,i)
  if i==1 then return 'Evasion','','aura-icon',1,'',10,GetTime()+8,'player',false,false,id end
 end
 driver:Fire('OnEvent','UNIT_AURA','target');driver:Fire('OnUpdate',.1)
 assert(buff.rows[1].time.text=='8s'and buff.rows[1].icon.texture=='aura-icon')
 assert(not dot:IsShown(),'missing debuff reader must not scan buffs')
 emit('SPELL_AURA_REMOVED',id,'Evasion')
 assert(not buff:IsShown())
 emit('SPELL_CAST_SUCCESS',14185,'Preparation')
 assert(cd.count==1 and cd.rows[1].entry.name=='Preparation')
 a.enabled=false;timers.Apply()
end

checkSpellFallback({GetSpellInfo=function(id)if id==5277 then return {name='Evasion',iconID=123}end end},'Evasion',123)
checkSpellFallback(nil,'Spell',questionMark)
print('PASS: modern spell metadata and missing spell or aura API fallbacks in combat timers')
