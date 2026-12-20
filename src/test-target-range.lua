local settings={priestAbsorbPlayer=false,priestAbsorbTarget=false,priestAbsorbTargetTarget=false}
local enabled,hasTarget,unitVisible,dead,selfTarget=true,false,true,false,false
local reaction,distance,race='friendly',35,'Human'
local tabsRead,spellCalls,interactCalls=0,{},0
local spells={
 [1]={name='Heal',minimum=0,maximum=20,helpful=true},
 [2]={name='Heal',minimum=0,maximum=40,helpful=true},
 [3]={name='Dispel',minimum=0,maximum=25,helpful=true,unusable=true},
 [4]={name='Shot',minimum=8,maximum=35,harmful=true},
 [5]={name='Shock',minimum=0,maximum=20,harmful=true},
 [6]={name='Melee',minimum=0,maximum=0,harmful=true},
 [7]={name='Passive',minimum=0,maximum=60,passive=true},
}
local function yes(value)return value==1 or value==true end
local function noop()end
local methods={}
local function widget(parent)
 local frame=setmetatable({shown=true,parent=parent,children={},scripts={},events={},width=400,height=180},{__index=methods})
 if parent then table.insert(parent.children,frame)end
 return frame
end
function methods:IsShown()return self.shown end
function methods:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
local function notify(frame,event)
 if frame.scripts[event]then frame.scripts[event](frame)end
 for _,child in ipairs(frame.children)do if child.shown then notify(child,event)end end
end
function methods:Show()
 if self.shown then return end
 self.shown=true
 if self:IsVisible()then notify(self,'OnShow')end
end
function methods:Hide()
 local wasVisible=self:IsVisible()
 self.shown=false
 if wasVisible then notify(self,'OnHide')end
end
function methods:CreateFontString()return widget(self)end
function methods:CreateTexture()return widget(self)end
function methods:SetScript(event,fn)self.scripts[event]=fn end
function methods:RegisterEvent(event)self.events[event]=true end
function methods:UnregisterAllEvents()self.events={}end
function methods:SetSize(w,h)self.width,self.height=w,h end
function methods:GetWidth()return self.width end
function methods:GetHeight()return self.height end
function methods:GetParent()return self.parent end
function methods:SetParent(parent)self.parent=parent end
function methods:SetPoint(...)self.point={...}end
function methods:SetClampedToScreen(value)self.clamped=value end
function methods:EnableMouse(value)self.mouseEnabled=value end
function methods:SetTexture(texture)self.texture=texture end
function methods:SetAllPoints(relative)self.allPoints=relative end
function methods:SetWordWrap(value)self.wrap=value end
function methods:SetText(text)self.text=text;self.writes=(self.writes or 0)+1 end
function methods:SetTextColor(...)self.color={...}end
function methods:GetStringWidth()
 local _,glyphs=self.text:gsub('[^\128-\191]','')
 return glyphs*self.fontSize*.62
end
function methods:GetStringHeight()return self.fontSize end
function methods:GetFrameLevel()return 4 end
function methods:GetTexCoord()return 0,1,0,1 end
for _,name in ipairs({'SetFrameLevel','ClearAllPoints','SetVertexColor','SetAlpha',
 'SetMinMaxValues','SetBlendMode','SetStatusBarTexture','SetStatusBarColor','SetValue','SetTexCoord','SetJustifyH','SetJustifyV',
 'SetScrollChild','SetScale'})do methods[name]=noop end
function methods:SetFrameLevel(level)self.frameLevel=level end
function CreateFrame(_,_,parent)return widget(parent)end
TargetFrame=widget();TargetFrame:Hide();TargetFramePortrait=widget()
function UnitExists(unit)return unit=='player'or unit=='target'and hasTarget and 1 end
function UnitIsVisible()return unitVisible and 1 end
function UnitIsDeadOrGhost()return dead and 1 end
function UnitIsUnit()return selfTarget and 1 end
function UnitCanAttack()return reaction=='hostile'and 1 or 0 end
function UnitCanAssist()return reaction=='friendly'and 1 or 0 end
function UnitRace()return race,race end
function UnitClass()return 'Hunter','HUNTER'end
function UnitName()return 'Test target'end
function UnitPowerType()return 0 end
function GetNumSpellTabs()tabsRead=tabsRead+1;return 2 end
function GetSpellTabInfo(tab)return nil,nil,tab==1 and 0 or 4,4 end
function GetSpellLink(slot,book)
 assert(book=='spell')
 if spells[slot]then return ('|Hspell:%d|h[%s]|h'):format(1000+slot,spells[slot].name)end
end
function GetSpellInfo(id)
 local spell=spells[id-1000]
 if not spell then return end
 return spell.name,'rank','icon',5,false,0,2000,spell.minimum,spell.maximum
end
function IsPassiveSpell(slot)return spells[slot]and spells[slot].passive and 1 end
function IsHelpfulSpell(slot)return spells[slot].helpful and 1 or 0 end
function IsHarmfulSpell(slot)return spells[slot].harmful and 1 or 0 end
function IsSpellInRange(slot,book,unit)
 assert(book=='spell'and unit=='target')
 spellCalls[slot]=(spellCalls[slot]or 0)+1
 local spell=spells[slot]
 if spell.unusable then return nil end
 assert((reaction=='friendly'and spell.helpful)or(reaction=='hostile'and spell.harmful))
 return distance>=spell.minimum and distance<=spell.maximum and 1 or 0
end
local thresholds={Human={[3]=8,[2]=9,[4]=28},Tauren={[3]=6,[2]=7,[4]=25}}
function CheckInteractDistance(unit,index)
 assert(unit=='target')
 interactCalls=interactCalls+1
 return distance<=thresholds[race][index]and 1 or nil
end
function InCombatLockdown()return false end
local C={modules={},schemas={interface={sections={}}},IsClientFlag=yes,Number=tostring,
 Font=function(label,size)label.fontSize=size end,
 Color=function(value,fallback)
  if value then return value.r,value.g,value.b,1 end
  return unpack(fallback)
 end}
local E={CPA=C,Interface={ApplySettings=noop},ModuleEnabled=function(module)return enabled and module=='playerframe'end,
 Settings=function()return settings end}
EpochModsStormscion=E
dofile('cpa-playerframe.lua')
local section
for _,candidate in ipairs(C.schemas.playerframe.sections)do if candidate.id=='target_range'then section=candidate end end
assert(section and #section.fields==6)
assert(section.fields[1].key=='targetRange'and section.fields[1].default==false)
assert(section.fields[2].key=='targetRangeSize'and section.fields[2].default==25 and section.fields[2].min==20 and section.fields[2].max==44)
for i=2,#section.fields do
 assert(section.fields[i].visibleWhen.key=='targetRange'and section.fields[i].visibleWhen.equals==true)
end
local P=E.PlayerFrame
P.ApplySettings=noop;P.BarTexture=noop
dofile('epoch-mods-frame-presentation.lua')
dofile('epoch-mods-unitframe-preview.lua')

P.ApplySettings()
assert(#TargetFrame.children==0,'disabled range must allocate nothing')
TargetFrameTextureFrame={GetFrameLevel=function()return 720 end}
settings.targetRange=true
P.ApplySettings()
local driver=assert(TargetFrame.children[1]);local badge=driver.rangeBadge;local label=badge.label
assert(badge.frameLevel>TargetFrameTextureFrame:GetFrameLevel() and badge.rim.point[4]==0 and badge.rim.point[5]==0)
assert(badge.disk.texture==[[Interface\Minimap\UI-Minimap-Background]] and badge.disk.allPoints==badge)
assert(badge.width==25 and badge.height==25 and badge.clamped and badge.mouseEnabled==false)
assert(badge.point[1]=='CENTER'and badge.point[2]==TargetFramePortrait and badge.point[3]=='TOPRIGHT'and badge.point[4]==-29 and badge.point[5]==4)
assert(label.point[1]=='CENTER'and label.point[2]==badge and label.wrap==false)
local function event(name,unit)
 assert(driver.events[name],name)
 driver.scripts.OnEvent(driver,name,unit)
end
local function tick(dt)driver.scripts.OnUpdate(driver,dt or .2)end
local function expect(text,sample)
 sample=sample or badge
 local numerals=sample.label
 assert(numerals:IsVisible()and numerals.text==text,tostring(numerals.text)..' expected '..text)
 assert(sample.disk:IsVisible()and sample.width==sample.height)
 local w,h=numerals:GetStringWidth(),numerals:GetStringHeight()
 assert(w*w+h*h<=(sample.width-(sample.width<28 and 2 or 6))^2,'numerals must fit inside the circle')
end
assert(not driver.scripts.OnUpdate and tabsRead==0 and interactCalls==0)
TargetFrame:Show()
assert(not driver.scripts.OnUpdate and not badge:IsShown())
hasTarget=true;event('PLAYER_TARGET_CHANGED')
expect('40')
assert(badge.direction==-1 and badge.arrow[1].point[5]<0 and label.fontSize>=12)
assert(label.point[4]==0 and label.point[5]==1)
assert(tabsRead==1 and spellCalls[2]==1 and spellCalls[3]==1 and not spellCalls[1])
assert(not spellCalls[4]and not spellCalls[6]and not spellCalls[7])
assert(badge.rim.texture==[[Interface\Minimap\MiniMap-TrackingBorder]])
local moved={}
P.TargetRange.Move(moved,15,-9,1.25,.75)
assert(moved.targetRangeX==20 and moved.targetRangeY==-12 and moved.targetRangeSize==31)
local initialWrites=label.writes
tick(.15);assert(spellCalls[2]==1)
tick(.05);assert(spellCalls[2]==2 and tabsRead==1 and label.writes==initialWrites)
settings.targetRangeSize,settings.targetRangeX,settings.targetRangeY=30,6,4
settings.targetRangeColor={r=.2,g=.4,b=.6}
P.ApplySettings()
assert(badge.width==30 and badge.height==30 and badge.point[4]==-23 and badge.point[5]==8 and label.color[2]==.4)
expect('28–40')
assert(spellCalls[2]==2,'applying a style must not force a range sample')

spells[2].maximum=36
event('SPELLS_CHANGED');event('PLAYER_TALENT_UPDATE');event('GLYPH_UPDATED')
assert(tabsRead==1)
tick();expect('28–36');assert(tabsRead==2)
reaction,distance='hostile',30
event('UNIT_FACTION','focus');expect('28–36')
event('UNIT_FACTION','target');expect('28–35');assert(tabsRead==2)
distance=12;tick();expect('9–20')
distance=45;tick();expect('>35')
spells[5].unusable=true;tick();expect('>28')

local interact=CheckInteractDistance
CheckInteractDistance=nil
tick();assert(not badge:IsShown(),'a failed minimum-range spell cannot establish a lower bound')
settings.targetRangeHideUnknown=false;P.ApplySettings();expect('?')
distance=15;tick();expect('8–35')
unitVisible=false;tick();expect('?')
unitVisible,dead=true,true;event('UNIT_FLAGS','target');expect('?')
dead,selfTarget=false,true;event('PLAYER_TARGET_CHANGED');expect('?')
settings.targetRangeHideUnknown=true;P.ApplySettings();assert(not badge:IsShown())
selfTarget=false

CheckInteractDistance=interact
reaction,distance='friendly',5
TargetFrame:Hide()
assert(not driver.scripts.OnUpdate and not badge:IsShown())
event('PLAYER_ENTERING_WORLD');assert(not driver.scripts.OnUpdate and tabsRead==2)
TargetFrame:Show();expect('≤8');assert(tabsRead==3)
hasTarget=false;event('PLAYER_TARGET_CHANGED')
assert(not driver.scripts.OnUpdate and not badge:IsShown())
enabled=false;P.ApplySettings()
assert(not driver:IsShown()and not next(driver.events))
enabled,hasTarget,race=true,true,'Tauren'
P.ApplySettings();expect('≤6')
hasTarget=false;tick();assert(not driver.scripts.OnUpdate and not badge:IsShown())

local view=widget()
local scans,checks=tabsRead,interactCalls
P.PreviewUI.RenderEmbedded(view,section)
local preview=view.unitFrameSample.range.labels.rangeBadge
expect('28–40',preview)
assert(preview.width==30 and preview.point[4]==-23 and preview.label.color[2]==1 and preview.point[2]==view.unitFrameSample.range.portrait)
assert(preview.disk.texture==badge.disk.texture and not preview.clamped)
settings.targetRangeSize,settings.targetRangeX,settings.targetRangeY=44,100,-50
P.PreviewUI.RenderEmbedded(view,section)
expect('28–40',preview)
local sample=view.unitFrameSample.range
assert(sample.point[4]+190+preview.point[4]+preview.width/2<=view.unitFrameSample.scene.width)
assert(-sample.point[5]+12-preview.point[5]+preview.height/2<=view.unitFrameSample.scene.height)
settings.targetRange=false
P.ApplySettings();P.PreviewUI.RenderEmbedded(view,section)
assert(not preview:IsShown()and not driver:IsShown()and not next(driver.events))
assert(tabsRead==scans and interactCalls==checks,'the sample must never read live range')
-- An unchanged reading must still change color when the preferred ability changes.
local originalInfo=GetSpellInfo
local class,power,stance,stealth='DRUID',1,1,false
function UnitClass()return class,class end
function UnitPowerType()return power end
function GetShapeshiftForm()return stance end
function IsStealthed()return stealth end
local names={[16979]='Shot',[5176]='Shock',[100]='Shot',[20252]='Shock',[1776]='Shock',[1833]='Shot'}
function GetSpellInfo(id)if names[id]then return names[id]end;return originalInfo(id)end
settings.targetRange=true;reaction='hostile';hasTarget=true;distance=25;spells[5].unusable=false
P.ApplySettings();assert(label.color[2]==1)
power=0;tick();assert(label.color[1]==1 and label.color[2]<.4)
class='WARRIOR';event('SPELLS_CHANGED');tick();assert(label.color[2]==1)
stance=3;tick();assert(label.color[2]<.4)
class='ROGUE';event('SPELLS_CHANGED');tick();assert(label.color[2]<.4)
stealth=true;tick();assert(label.color[2]==1)
reaction='friendly';distance=52
E.GroupFrames={TargetFadeRange=function()return 40,false end}
tick();expect('>40');assert(label.color[1]==label.color[2])
P.TargetRange.SetEditing(true);assert(not driver:IsShown()and not driver.scripts.OnUpdate)
P.TargetRange.SetEditing(false);assert(driver:IsShown());expect('>40')
settings.targetRangeSize=20;P.ApplySettings();expect('40')
assert(badge.direction==1 and badge.arrow[1].point[5]>0)
settings.targetRangeSize=25;P.ApplySettings();expect('40')
assert(badge.arrow[1].point[5]==10 and label.fontSize>=12)
settings.targetRangeSize=30;P.ApplySettings();expect('>40')
assert(not badge.arrow[1]:IsShown())
print('PASS: target range intervals, visibility, invalidation, settings and embedded preview')
