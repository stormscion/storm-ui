-- Original-client mocks deliberately omit modern region APIs and reject unknown calls.
local modulePath=assert(arg[1])
if arg[2]=='--standalone-timers' or arg[2]=='--motion95-route'then
 local directory=modulePath:match('^(.*[/\\])')or''
 arg={modulePath,directory..'CPAShield.lua',arg[2],directory..'../StormUIShieldRuntime/Engine.lua'}
 return dofile('test-cpa-shield.lua')
end
local frames,fonts={},{}
local now,combat=100,false
local hp,mana,maxhp,maxmana=4320,3480,6000,6000
local cast,channel
local buffs={}
local function noop()end
local function check(v,msg)assert(v,msg)end
local function near(a,b,msg)assert(math.abs(a-b)<1e-5,(msg or'value')..': '..tostring(a)..' ~= '..tostring(b))end
local function ribbonCrossAt(stroke,at,edge)
 local horizontal=stroke.bounds.horizontal
 for _,texture in ipairs(stroke.textures)do
  local q=texture.resourceQuad
  local along,span=q.y1,q.dy
  if horizontal then along,span=q.x1,q.dx end
  if not q.empty and at>=along-1e-7 and at<=along+span+1e-7 then
   local t=(at-along)/span
   if horizontal then return -q.y1-q.dy*t+q.ny*edge end
   return q.x1+q.dx*t+q.nx*edge
  end
 end
 error('No ribbon geometry at '..at)
end

local function ribbonEndSlopes(stroke)
 local g=stroke.bounds
 local low,high=g.horizontal and g.left or g.bottom,g.horizontal and g.right or g.top
 -- Measure a half-unit from each cap, well inside the old padded region.
 return (ribbonCrossAt(stroke,low+.5,1)-ribbonCrossAt(stroke,low,1))/.5,
  (ribbonCrossAt(stroke,high,-1)-ribbonCrossAt(stroke,high-.5,-1))/.5
end
local common={}
function common:SetPoint(...)self.points={...}end
function common:ClearAllPoints()self.points={}end
function common:SetAllPoints(p)self.all=p end
function common:SetWidth(v)self.width=v end
function common:SetHeight(v)self.height=v end
function common:SetSize(w,h)self.width=w;self.height=h end
function common:GetWidth()return self.width end
function common:GetHeight()return self.height end
function common:GetSize()return self.width,self.height end
function common:SetAlpha(v)self.alpha=v end
function common:GetAlpha()return self.alpha end
function common:Show()self.shown=true end
function common:Hide()self.shown=false end
function common:IsShown()return self.shown end
function common:IsVisible()return self.shown and(not self.parent or self.parent:IsVisible())end
function common:GetParent()return self.parent end
local texture={}
function texture:GetTexture()return self.texture end
for k,v in pairs(common)do texture[k]=v end
function texture:SetTexture(path,...)
 if type(path)=='string'then for _,v in ipairs({...})do check(type(v)=='boolean','legacy texture wrap must be boolean')end end
 self.texture=path;self.textureArgs={...}
end
function texture:SetTexCoord(...)self.coords={...}end
function texture:SetVertexColor(...)self.color={...}end
function texture:SetBlendMode(mode)self.blend=mode end
function texture:SetGradientAlpha(...)self.gradient={...}end
local font={}
for k,v in pairs(common)do font[k]=v end
function font:SetFont(path,size,flags)self.fontPath=path;self.fontSize=size;self.flags=flags end
function font:SetText(v)self.text=v end
function font:SetTextHeight(v)self.textHeight=v end
function font:SetFormattedText(fmt,...)self.text=string.format(fmt,...)end
function font:SetTextColor(...)self.color={...}end
font.SetJustifyH=noop
local frame={}
for k,v in pairs(common)do frame[k]=v end
function frame:SetScript(key,fn)self.scripts[key]=fn end
function frame:RegisterEvent(key)self.events[key]=true end
function frame:UnregisterEvent(key)self.events[key]=nil end
function frame:SetScale(v)self.scale=v end
function frame:GetScale()return self.scale end
function frame:GetCenter()return self.cx or 400,self.cy or 300 end
function frame:GetFrameLevel()return self.level end
function frame:SetFrameLevel(v)self.level=v end
function frame:GetFrameStrata()return 'MEDIUM'end
function frame:SetBackdropColor(...)self.backdropColor={...}end
local function object(kind,parent,methods)
 local o={kind=kind,parent=parent,width=1,height=1,scale=1,alpha=1,shown=true,level=1,scripts={},events={},points={}}
 return setmetatable(o,{__index=function(_,key)
  return methods[key]
 end})
end
function frame:CreateTexture()return object('Texture',self,texture)end
function frame:CreateFontString()local f=object('FontString',self,font);fonts[#fonts+1]=f;return f end
for _,key in ipairs({'SetMovable','SetClampedToScreen','SetFrameStrata','SetBackdrop','SetBackdropBorderColor',
 'RegisterForDrag','StartMoving','StopMovingOrSizing','EnableMouse'})do frame[key]=noop end
local status={}
for k,v in pairs(frame)do status[k]=v end
function status:SetMinMaxValues(lo,hi)self.min=lo;self.max=hi end
function status:GetMinMaxValues()return self.min or 0,self.max or 1 end
function status:SetValue(v)
 self.value=v
 if self.nativeTexture then self.nativeTexture:SetAlpha(1);self.nativeTexture:Show()end
end
function status:GetValue()return self.value end
function status:SetStatusBarTexture(path)
 if not rawget(self,'nativeTexture')then self.nativeTexture=self:CreateTexture()end
 self.nativeTexture:SetTexture(path)
 self.nativeTexture:SetAlpha(1);self.nativeTexture:Show()
end
function status:GetStatusBarTexture()return rawget(self,'nativeTexture')end
function status:SetStatusBarColor(...)self.barColor={...}end
function status:GetStatusBarColor()return unpack(self.barColor or{1,1,1,1})end
function CreateFrame(kind,name,parent,template)
 check(kind~='AuraContainer','no modern native AuraContainer')
 check(template~='BackdropTemplate'and template~='CustomAuraContainerTemplate','no modern template')
 local f=object(kind,parent,kind=='StatusBar'and status or frame)
 frames[#frames+1]=f;return f
end
UIParent=object('Frame',nil,frame)
GameFontNormal={GetFont=function()return'Fonts\\FRIZQT__.TTF',12,''end}
local settings={enabled=true}
if arg[2]=='--custom-position'then settings={enabled=true,layoutStyle=2,parallelScale=.8,parallelX=123,parallelY=44,parallelDistance=200,parallelDirection=1}end
local colorSettings={}
function frame:UnregisterAllEvents()self.events={}end
if arg[2]=='--cast-color'then
 settings.lanes={castSpellColorEnabled=true,castSpellColorId='10060',castSpellColorValue={.19,.37,.91}}
end
local function setTint(key,bar,id,filter,color,power,target)
 if not colorSettings.rules[key]then colorSettings.order[#colorSettings.order+1]=key end
 colorSettings.rules[key]={enabled=true,bar=bar,spell=tostring(id),filter=filter,color=color,power=power,target=target or 3}
 return colorSettings.rules[key]
end
EpochModsStormscion={CPA={schemas={},ManaCycleAvailable=function()return true end},Settings=function(id)
 if id=='conditionalColors'then return colorSettings end
 check(id=='resources');return settings
end,ModuleEnabled=function()return settings.enabled end}
PriestShieldVisualDB={textFontSize=14,textOutline='thick',textColor={1,.91,.43}} -- frozen pre-v3 comparison fixture only
settings.shield={textFontSize=14,textOutline='thick',textColor={1,.91,.43}}
wipe=function(t)for k in pairs(t)do t[k]=nil end return t end
GetTime=function()return now end
InCombatLockdown=function()return combat end
UnitClass=function()return'Priest','PRIEST'end
UnitHealth=function()return hp end;UnitHealthMax=function()return maxhp end
UnitMana=function()return mana end;UnitManaMax=function()return maxmana end
local tintTestPower=0
if arg[2]=='--readout-aura-tint'then
 UnitPowerType=function()return tintTestPower end
 UnitPower=function(_,kind)return kind==0 and mana or 65 end
 UnitPowerMax=function(_,kind)return kind==0 and maxmana or 100 end
end
local castBuffNames={[10060]='Power Infusion',[10061]='Power Infusion',[14751]='Inner Focus'}
GetSpellInfo=function(id)
 if arg[2]=='--cast-color'and castBuffNames[id]then return castBuffNames[id],nil,'buff-icon',0,false,0 end
 if id=='Claw'then return id,nil,'icon',45,false,3 end
 if id=='Pummel'then return id,nil,'icon',10,false,1 end
 return tostring(id),nil,'icon',id=='Renew'and 150 or 0,false,0
end
UnitBuff=function(_,index)
 local b=buffs[index];if not b then return end
 return (arg[2]=='--cast-color'and castBuffNames[b.id])or tostring(b.id),nil,'icon',1,nil,b.duration,b.expires,'player',nil,nil,b.id
end
if arg[2]=='--cast-color'then UnitAura=function(unit,index,filter)if filter=='HELPFUL'then return UnitBuff(unit,index)end end end
UnitCastingInfo=function()if cast then return'Heal',cast.rank or'Rank1','Heal','icon',cast[1]*1000,cast[2]*1000 end end
UnitChannelInfo=function()if channel then return'Channel','Rank1','Channel','icon',channel[1]*1000,channel[2]*1000 end end
dofile(modulePath)
local R=EpochModsStormscion.Resources
check(R and not next(R.meters),'lazy meters before player login')
R.HandleEvent('PLAYER_LOGIN')
if arg[2]=='--hold-active-lanes'then
 function frame:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end
 function frame:GetScript(key)return self.scripts[key]end
 function status:GetEffectiveScale()return frame.GetEffectiveScale(self)end
 function status:SetOrientation(value)self.orientation=value end
 function font:GetText()return self.text end
 function font:GetStringWidth()return #(self.text or'')*(self.fontSize or 12)*.5 end
 UnitExists=function()return false end
 UnitIsDeadOrGhost=function()return false end
 UnitAura=function(unit,index,filter)if filter=='HELPFUL'then return UnitBuff(unit,index)end end
 local directory=modulePath:match('^(.*[/\\])')or''
 dofile(directory..'CPAShield.lua')
 local L=R.TimerLanes
 local c=L.GetSettings()
 for _,key in ipairs(L.keys)do c[key..'Source']=1;c[key..'Deleted']=false end
 c.enabled=true;c.sharedSource=2;c.timingGuides=false
 settings.shield.enabled=false;settings.shield.attach=1
 settings.health.visibility=3;settings.mana.visibility=1
 settings.health.textEnabled=true;settings.health.textMode=3;c.sharedValue=true
 settings.parallelDistance=24
 local h=R.meters.health
 local function curve()
  local anchor=h.castLayer.points
  check(anchor[2]==h.root,'cast layer is attached to the health anchor')
  local values={h.root.points[4],h.root.points[5],h.cast.laneOffset}
  for _,fraction in ipairs({.1,.35,.5,.8,.95})do
   local x,y=R.LaneAPI.EdgePoint(h.cast,fraction)
   values[#values+1]=x+h.root.points[4]
   values[#values+1]=y+h.root.points[5]
  end
  return values
 end
 local function checkHealCast(compact,horizontal)
  local side=h.geometry.offset<0 and 1 or -1
  c.compact=compact
  settings.health.textX=2+28*side;settings.health.textY=-28*side
  hp=4000;settings.parallelHorizontal=horizontal;R.ApplySettings()
  now=now+.4;R.Tick(.04)
  check(h.geometry.horizontal==horizontal and R.VisibleResourceMeter(h),'health segment starts visible in the requested orientation')
  local started=now
  cast={started,started+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
  check(h.cast.active,'first cast appears immediately')
  near(h.cast.gate:GetValue(),0,'first cast starts empty')
  local initial=curve()
  now=started+.2;R.Tick(.04)
  for i,v in ipairs(curve())do near(v,initial[i],'first update keeps the cold cast position')end
  now=started+1;hp=maxhp;R.HandleEvent('UNIT_HEALTH','player')
  now=started+1.4;R.Tick(.04)
  check(not R.VisibleResourceMeter(h),'full health hides the segment before the cast finishes')
  check(h.cast.active,'cast survives the hidden health segment')
  near(h.cast.gate:GetValue(),.7,'cast continues to progress')
  for i,v in ipairs(curve())do near(v,initial[i],'live cast retains its anchor and curve with compaction '..tostring(compact))end
  cast={started+.2,started+2.2};R.HandleEvent('UNIT_SPELLCAST_DELAYED','player','Heal')
  near(h.cast.gate:GetValue(),.6,'pushback updates actual cast progress')
  for i,v in ipairs(curve())do near(v,initial[i],'pushback retains the live cast curve')end
  now=started+2.2;cast=nil;R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Heal');R.Tick(.04)
  check(R.CastFX.result,'result plays at the held location')
  for i,v in ipairs(curve())do near(v,initial[i],'cast result retains the completed curve')end
  now=started+2.9;R.Tick(.04)
  check(not R.CastFX.result,'cast result has finished')
  check(math.abs(h.root.points[4]-initial[1])+math.abs(h.root.points[5]-initial[2])>1e-5,'health bank reflows after the cast result')
  cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal');R.Tick(.04)
  check(h.cast.active and not R.VisibleResourceMeter(h),'next cast takes the current layout')
  local nextCurve=curve()
  check(math.abs(nextCurve[1]-initial[1])+math.abs(nextCurve[2]-initial[2])+math.abs(nextCurve[3]-initial[3])>1e-5,
   ('next cast does not inherit the previous position (%s vs %s)'):format(table.concat(nextCurve,',',1,3),table.concat(initial,',',1,3)))
  cast=nil;R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal');now=now+.7;R.Tick(.04)
 end
 for _,compact in ipairs({false,true})do
  for _,horizontal in ipairs({false,true})do checkHealCast(compact,horizontal)end
 end
 UnitGUID=function(unit)if unit=='player'then return 'Player'end end
 local swingSpeed=2
 UnitAttackSpeed=function()return swingSpeed end
 local function hit()
  R.Swings.HandleEvent(nil,'COMBAT_LOG_EVENT_UNFILTERED',now,'SWING_MISSED','Player',nil,0,'Target',nil,0,'MISS')
 end
 local side=h.geometry.offset<0 and 1 or -1
 settings.parallelDistance=320;settings.health.textEnabled=false;c.sharedValue=false;c.extraBarAValue=false
 c.compact=false;c.sharedSource=9;c.extraBarASource=2
 c.extraLanes={{key='extraBarA',segment='health',edge=side,rank=1}}
 for _,horizontal in ipairs({false,true})do
  settings.parallelHorizontal=horizontal;R.ApplySettings()
  local swing,castLane=L.slots.shared,L.slots.extraBarA
  check(swing.compactGroup==castLane.compactGroup,'swing and cast share a fixed lane group')
  local started=now
  hit()
  cast={started,started+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
  check(h.cast.active and swing.host:IsShown(),'first cast starts alongside a live swing')
  local initial=curve()
  near(h.cast.laneOffset,castLane.baseOffset,'first cast starts outside the active swing')
  now=started+1;R.Swings.HandleEvent(nil,'PLAYER_LEAVE_COMBAT');R.Tick(.04)
  check(not swing.host:IsShown(),'swing disappears halfway through the cast')
  local closed=castLane.baseOffset-side*(swing.compactWidth+c.gap)
  near(castLane.wantedOffset,closed,'fixed layout offers the empty swing slot')
  for i,v in ipairs(curve())do near(v,initial[i],'live cast holds when the swing gap closes')end
  now=started+2;cast=nil;R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Heal')
  now=started+2.7;R.Tick(.04)
  near(castLane.offset,closed,'the empty swing gap closes after the cast result')
  cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
  check(h.cast.active,'next cast starts immediately in the closed gap')
  near(h.cast.laneOffset,closed,'next cast uses the closed gap')
  local nextCurve=curve()
  hit()
  for i,v in ipairs(curve())do near(v,nextCurve[i],'a new swing cannot move the cast out of the closed gap')end
  check(math.abs(swing.offset-castLane.offset)>=(swing.activeWidth+castLane.activeWidth)/2+c.gap-1e-5,'the arriving swing clears the held cast')
  cast=nil;R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal')
  R.Swings.HandleEvent(nil,'PLAYER_LEAVE_COMBAT');now=now+.7;R.Tick(.04)
 end
 c.compact=true;c.sharedSource=7;c.sharedIds='139';c.extraBarASource=9;c.extraBarBSource=7;c.extraBarBIds='15271'
 c.extraLanes[2]={key='extraBarB',segment='health',edge=side,rank=2}
 R.ApplySettings()
 local first,swing,arrival=L.slots.shared,L.slots.extraBarA,L.slots.extraBarB
 check(first.compactGroup==swing.compactGroup and swing.compactGroup==arrival.compactGroup,'timers share a compact lane group')
 local began=now
 buffs={{id=139,duration=1,expires=began+1}};R.HandleEvent('UNIT_AURA','player')
 local inner=first.offset-first.activeWidth*side/2
 hit()
 local outer=swing.offset
 now=began+.6;swingSpeed=3;R.Swings.HandleEvent(nil,'UNIT_ATTACK_SPEED','player')
 near(swing.offset,outer,'respeed preserves the ongoing swing slot')
 now=began+1.2;buffs={{id=15271,duration=1,expires=began+2.2}};R.HandleEvent('UNIT_AURA','player')
 check(not first.host:IsShown() and arrival.host:IsShown(),'an aura leaves and another arrives during the swing')
 near(arrival.offset-arrival.activeWidth*side/2,inner,'new timer takes the inner hole')
 near(swing.offset,outer,'new arrival leaves the swing in place')
 check(side*(swing.offset-arrival.offset)>=(swing.activeWidth+arrival.activeWidth)/2+c.gap-1e-5,'new arrival clears the live swing')
 now=began+2.3;buffs={};R.HandleEvent('UNIT_AURA','player')
 near(swing.offset,outer,'swing stays put after both auras disappear')
 now=began+2.71;R.Tick(.04)
 check(swing.selected.ready,'main hand reaches its persistent ready state')
 near(swing.offset-swing.activeWidth*side/2,inner,'ready swing reflows inward')
 hit();near(swing.offset-swing.activeWidth*side/2,inner,'the next swing starts in the new slot')
 now=began+2.9;buffs={{id=139,duration=0,expires=0}};R.HandleEvent('UNIT_AURA','player')
 check(first.host:IsShown()and side*(first.offset-swing.offset)>0,'a permanent aura starts outside the held swing')
 now=began+3.1;R.Swings.HandleEvent(nil,'PLAYER_LEAVE_COMBAT');R.Tick(.04)
 near(first.offset-first.activeWidth*side/2,inner,'a permanent aura compacts when the swing disappears')
 c.sharedSource=2;c.extraBarASource=1;c.otherInsideSource=7;c.otherInsideIds='17'
 settings.parallelDistance=24;settings.mana.textEnabled=false
 local function checkFacingTimers(compact)
  c.compact=compact
  buffs={};R.ApplySettings()
  local opposite=L.slots.otherInside
  local function center(slot)
   local meter=slot.meter
   return side*(meter.geometry.offset+(meter.readoutBankShift or 0)+slot.offset)
  end
  cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
  buffs={{id=17,duration=5,expires=now+5}};R.HandleEvent('UNIT_AURA','player')
  local healthCenter,manaCenter=center(first),center(opposite)
  now=now+.2;R.Tick(.04)
  local beforeArrival=curve()
  local bankShift=h.readoutBankShift
  buffs[2]={id=15271,duration=4,expires=now+4};R.HandleEvent('UNIT_AURA','player')
  check(h.readoutBankShift~=bankShift,'new arrival requires extra room between the banks')
  near(center(first),healthCenter,'facing arrival preserves the health cast center')
  near(center(opposite),manaCenter,'facing arrival preserves the mana aura center')
  local afterArrival=curve()
  for i=4,#afterArrival do near(afterArrival[i],beforeArrival[i],'bank expansion preserves the cast curve in screen coordinates')end
  check(math.abs(center(arrival)-manaCenter)>=(arrival.activeWidth+opposite.activeWidth)/2,'new lane clears the opposite bank')
  check(math.abs(center(arrival)-healthCenter)>=(arrival.activeWidth+first.activeWidth)/2,'new lane clears its held neighbor')
  local settled,thirdCenter=h.readoutBankShift,center(arrival)
  for step=1,24 do now=now+.01;R.Tick(.01)end
  near(h.readoutBankShift,settled,'bank spacing stabilizes after the arrival')
  near(center(arrival),thirdCenter,'new timer keeps its assigned position')
  near(center(first),healthCenter,'next frame retains the health cast center')
  near(center(opposite),manaCenter,'next frame retains the mana aura center')
  now=now+2;cast=nil;R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Heal')
  now=now+.7;R.Tick(.04)
  near(center(opposite),manaCenter,'timed aura retains its position when the cast disappears')
  now=now+3;buffs={};R.HandleEvent('UNIT_AURA','player');R.Tick(.04)
 end
 checkFacingTimers(true)
 checkFacingTimers(false)
 print('PASS: cast holds in both layouts and orientations, empty swing gaps, ready swings, and facing arrivals')
 os.exit(0)
end
if arg[2]=='--combo-spacing' or arg[2]=='--combo-number'then
 local directory=modulePath:match('^(.*[/\\])')or''
 function frame:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end
 function frame:GetScript(key)return self.scripts[key]end
 function status:GetEffectiveScale()return frame.GetEffectiveScale(self)end
 function status:SetOrientation(value)self.orientation=value end
 UnitClass=function()return 'Rogue','ROGUE'end
 UnitExists=function()return false end
 UnitIsDeadOrGhost=function()return false end
 dofile(directory..'CPAShield.lua')
 local L=R.TimerLanes
 local c=L.GetSettings()
 for _,key in ipairs(L.keys)do c[key..'Source']=1;c[key..'Deleted']=false end
 c.enabled=true;c.anchorFreeSource=11;c.otherOutsideSource=11
 settings.shield.attach=1;settings.shield.enabled=false
 check(R.Preview(true),'resource preview supplies all five combo cells')
 near(R.Get('lanes.comboSpacing'),0,'legacy layout defaults to its prior spacing')
 local function coordinates(slot,cell)
  local x,y=cell.points[4],cell.points[5]
  if slot.meter.geometry.horizontal then return x,-y end
  return y,x
 end
 if arg[2]=='--combo-number'then
  EpochModsStormscion.CPA.Font=function(fs,size,flags)fs:SetFont([[Fonts\FRIZQT__.TTF]],size,flags)end
  local N=R.ComboPoints
  local slot,playlistSlot=L.slots.anchorFree,L.slots.otherOutside
  local host=slot.comboHost
  check(R.Get('lanes.comboStyle')==1 and R.Get('lanes.comboNative'),'legacy defaults show native dots')
  check(#host.cells==5 and not host.number,'default preview only allocates dots')
  assert(R.Set('lanes.comboCompact',true,true))
  assert(R.Set('lanes.comboSpacing',20,true))
  assert(R.Set('lanes.otherOutsideSource',8,true))
  local tint={.2,.4,.6}
  c.otherOutsideItems={{type='timer',source=11,color=tint}}
  c.anchorFreeOpacity=80;c.anchorFreeOocFade=true;c.anchorFreeOocOpacity=50
  assert(R.Set('lanes.comboStyle',3))
  for _,horizontal in ipairs({false,true})do
   assert(R.Set('parallelCurvature',1.5,true))
   assert(R.Set('parallelHorizontal',horizontal))
   local number=assert(host.number)
   local along,cross=coordinates(slot,number)
   local g=slot.meter.geometry
   near(along,0,'the readout sits at the midpoint')
   near(cross,g.offset+slot.fill.laneOffset+16*g.curvature*g.mirror,'the circle follows the same lane and bend as the dots')
   near(number:GetWidth(),14,'dot compactness and spacing leave circle size at the configured diameter')
   near(playlistSlot.comboHost.number.ready.color[2],tint[2],'priority-list tint carries through to the circle')
   check(number.readoutText:IsShown()and number.readoutText.text=='3','preview displays the sample count')
   check(number.readoutText.points[1]=='CENTER'and number.readoutText.points[2]==number,'numeral is centered in the circle')
   for _,f in ipairs(host.cells)do check(not f:IsShown(),'number mode hides reused dots')end
  end
  local points,playerClass,power=0,'ROGUE',3
  local target,attackable,targetDead,playerDead='enemy-a',true,false,false
  UnitClass=function()return playerClass,playerClass end
  UnitPowerType=function()return power end
  UnitGUID=function(unit)return unit=='target'and target or unit=='player'and'player'or nil end
  UnitExists=function(unit)return UnitGUID(unit)~=nil end
  UnitCanAttack=function()return attackable end
  UnitIsDeadOrGhost=function(unit)return unit=='player'and playerDead or unit=='target'and targetDead end
  GetComboPoints=function(unit,against)check(unit=='player'and against=='target');return points end
  local function event(name,unit)N.driver.scripts.OnEvent(N.driver,name,unit)end
  local function update(count)points=count;event('UNIT_COMBO_POINTS','player')end
  local function step(dt)now=now+dt;return N.Render(now)end
  R.Preview(false)
  local number=host.number
  step(.3)
  check(host:IsShown()and number:IsShown()and not number.readoutText:IsShown(),'valid zero shows an empty circle without a numeral')
  near(host:GetAlpha(),.4,'number inherits lane and out-of-combat opacity')
  near(number.empty.color[1],c.comboEmptyColor[1],'empty circle retains its color')
  update(2)
  check(number.readoutText:IsShown()and number.readoutText.text=='2','a multi-point gain updates the numeral immediately')
  check(step(.1),'gain animation keeps the scheduler active')
  near(number.ready.color[4],.1/.16,'gain uses the custom dot fill rise')
  near(number.shine.color[4],.5*.65,'gain uses the custom dot shine')
  check(number.shine.blend=='ADD','gain shine uses additive blending')
  update(3);step(.1)
  near(number.shine.color[4],.5*.65,'gain restarts the pulse while already filled')
  update(2)
  near(number.shine.color[4],0,'spending a point does not replay an earlier gain')
  update(0)
  check(not number.readoutText:IsShown(),'spending the last point hides the numeral immediately')
  step(.3);near(number.ready.color[4],0,'the circle returns to empty')
  update(9);check(number.readoutText.text=='5','count stays in the supported range')
  target='enemy-b';points=4;event('PLAYER_TARGET_CHANGED')
  check(number.readoutText.text=='4'and number.shine.color[4]==0,'target swaps establish a baseline without a gain pulse')
  attackable=false;event('PLAYER_TARGET_CHANGED');step(.3)
  check(not host:IsShown()and not number.readoutText:IsShown(),'friendly targets hide the combo readout')
  attackable=true;targetDead=true;event('PLAYER_TARGET_CHANGED')
  check(not N.Get(now,false),'dead targets are ineligible')
  targetDead=false;target=nil;event('PLAYER_TARGET_CHANGED')
  check(not N.Get(now,false),'missing targets are ineligible')
  target='enemy-c';playerDead=true;event('PLAYER_DEAD')
  check(not N.Get(now,false),'dead players are ineligible')
  playerDead=false;playerClass='DRUID';power=0;event('UPDATE_SHAPESHIFT_FORM')
  check(not N.Get(now,false),'non-energy Druid forms are ineligible')
  power=3;event('UPDATE_SHAPESHIFT_FORM')
  check(number.readoutText:IsShown()and number.readoutText.text=='4','energy forms restore combo points')
  settings.layoutHidden=true;assert(R.ApplySettings())
  check(R.IsDisplaySuspended()and not next(N.driver.events)and not N.Render(now),'hidden layouts stop combo tracking and animation')
  settings.layoutHidden=false;assert(R.ApplySettings())
  check(number.readoutText:IsShown()and N.driver.events.UNIT_COMBO_POINTS,'resuming the layout restores tracking')
  assert(R.Set('lanes.comboStyle',2))
  check(not number:IsShown()and host.cells[3]:IsShown()and host.cells[3].border:IsShown(),'custom dots return without a leftover numeral')
  assert(R.Set('lanes.comboStyle',1))
  check(host.cells[3]:IsShown()and not host.cells[3].border:IsShown(),'native dots still use the original art')
  check(R.Get('lanes.comboCompact')and R.Get('lanes.comboSpacing')==20,'style changes preserve dot preferences')
  print('PASS: numeric combo layout, gain animation, target guards, tints, preview, and legacy dots')
  return
 end
 local function measure(slot)
  local meter=slot.meter
  local g=meter.geometry
  local span=(R.SegmentCount(settings.segmentCount)-1)*g.spacing
  local crosses,positions={},{}
  local center=g.offset+slot.fill.laneOffset
  local amplitude=g.curvature*g.mirror*16
  local cells=assert(slot.comboHost).cells
  local meshStep=0
  if meter.continuous then
   for _,texture in ipairs(meter.ribbons.back.textures)do
    local quad=texture.resourceQuad
    meshStep=math.max(meshStep,g.horizontal and quad.dx or quad.dy)
   end
  end
  for i,cell in ipairs(cells)do
   local along,cross=coordinates(slot,cell)
   positions[i],crosses[i]=along,cross
   if i>1 then check(along-positions[i-1]+1e-5>=cell:GetWidth(),'adjacent points clear the circle diameter')end
   local fraction=.5+along/span
   local expected
   if fraction>=0 and fraction<=1 then
    expected=math.sin(math.pi*fraction)*amplitude
    if meter.continuous then
     local fromRibbon=ribbonCrossAt(meter.ribbons.back,along,0)-g.offset
     local meshTolerance=math.abs(amplitude)*(math.pi*meshStep/span)^2/8+1e-5
     check(math.abs(fromRibbon-expected)<=meshTolerance,'continuous mesh agrees within its linear interpolation error')
    end
   else
    local extra=fraction<0 and fraction or 1-fraction
    expected=extra*math.pi*amplitude
   end
   near(cross-center,expected,'point follows the adjacent resource curve at its actual position')
  end
  for i=1,2 do
   near(positions[i]+positions[6-i],0,'centers are symmetric along the lane')
   near(crosses[i],crosses[6-i],'bend is symmetric across the lane')
   check((crosses[i+1]-crosses[i])*g.mirror>0,'bend is strictly monotone toward the midpoint')
  end
  near(positions[3],0,'middle point anchors the row')
  return positions[4],cells[3]:GetWidth(),positions[5],span
 end
 local health,mana=L.slots.anchorFree,L.slots.otherOutside
 for _,horizontal in ipairs({false,true})do
  for _,segments in ipairs({21,20,0})do
   for _,compact in ipairs({false,true})do
    assert(R.Set('parallelHorizontal',horizontal,true))
    assert(R.Set('parallelCurvature',2,true))
    assert(R.Set('segmentCount',segments,true))
    assert(R.Set('lanes.comboCompact',compact,true))
    assert(R.Set('lanes.comboNative',false,true))
    assert(R.Set('lanes.comboSpacing',0))
    local pitch,size,_,span=measure(health)
    near(size,compact and 15.4 or 14,'normal configurations keep the configured size')
    local footprint=(span+2*health.meter.segmentEndPadding-1.4*size)/4
    near(pitch,compact and math.min(footprint,size*1.25)or footprint,'zero keeps the original auto-fit pitch')
    assert(R.Set('lanes.comboSpacing',8))
    local spaced,_,outer,curveSpan=measure(health)
    near(spaced-pitch,8,'extra spacing adds to each of the four gaps')
    measure(mana)
    if not compact then check(outer>curveSpan/2,'full spacing can carry a point beyond the last segment center')end
    if segments==21 then
     local g=health.meter.geometry
     local alignedPitch=math.ceil(pitch/g.spacing)*g.spacing
     assert(R.Set('lanes.comboSpacing',alignedPitch-pitch))
     near(measure(health),alignedPitch,'spacing can align a point with a segment center')
     local rowIndex=11+math.floor(alignedPitch/g.spacing+.5)
     local pill=health.meter.segments[rowIndex].bar
     local cell=health.comboHost.cells[4]
     local along,cross=coordinates(health,cell)
     if horizontal then
      near(along,pill.points[4],'horizontal pill center matches the combo center')
      near(-cross,pill.points[5]-health.fill.laneOffset,'horizontal combo matches the real pill bend')
     else
      near(along,pill.points[5],'vertical pill center matches the combo center')
      near(cross,pill.points[4]+health.fill.laneOffset,'vertical combo matches the real pill bend')
     end
    end
   end
  end
  for _,native in ipairs({false,true})do
   assert(R.Set('parallelSpacing',4,true))
   assert(R.Set('lanes.comboSize',32,true))
   assert(R.Set('lanes.comboNative',native,true))
   assert(R.Set('lanes.comboCompact',true,true))
   assert(R.Set('lanes.comboSpacing',0))
   local _,size=measure(health)
   check(size<32,'oversized points shrink to clear each other on a short meter')
   assert(R.Set('lanes.comboSpacing',20))
   measure(health)
   assert(R.Set('parallelSpacing',9,true))
   assert(R.Set('lanes.comboSize',14,true))
  end
 end
 print('PASS: combo spacing and true curve geometry in both orientations, compact/full and native/circle modes')
 return
end
if arg[2]=='--readout-aura-tint'then
 local E=EpochModsStormscion
 local h,m=R.meters.health,R.meters.mana
 local hpText,powerText=h.text,m.text
 local harmful,scans={},0
 UnitAura=function(unit,index,filter)
  scans=scans+1
  if filter=='HELPFUL'then return UnitBuff(unit,index)end
  local aura=harmful[index]
  if aura then return tostring(aura.id),nil,'icon',1,aura.kind,aura.duration,aura.expires,'player',nil,nil,aura.id end
 end
 local function assertColor(actual,expected,message,alpha)
  for i=1,3 do near(actual[i],expected[i],message)end
  if alpha then near(actual[4],alpha,message..' alpha')end
 end
 local function advance(dt)now=now+dt;R.Tick(dt)end
 local function aura(id,kind)
  return {id=id,kind=kind,duration=5,expires=now+5}
 end
 local function update()
  R.HandleEvent('UNIT_AURA','player');advance(.24)
 end
 local red,blue,green={.9,.12,.2},{.15,.4,.9},{.1,.82,.32}
 local hRule=setTint('hpReadout',1,10060,1,red)
 local mRule=setTint('powerReadout',2,10061,2,blue)
 E.ConditionalColors.ApplySettings()
 buffs={aura(10060)};harmful={aura(10061,'Magic')};update()
 check(R.Get('statusTextAuraTint')==false,'legacy and fresh resource settings default off')
 assertColor(h.segments[1].bar.barColor,red,'helpful aura paints the health bar')
 assertColor(m.segments[1].bar.barColor,blue,'harmful aura paints the power bar')
 assertColor(h.text.color,settings.health.color,'health readout keeps default meter color')
 assertColor(m.text.color,settings.mana.color,'power readout keeps default meter color')
 assertColor(h.alertText.color,settings.health.lowColor,'warning color stays independent when off')

 local custom={.8,.65,.2,.64}
 R.Set('statusTextInherit',false,true);R.Set('health.textColor',custom)
 assertColor(h.text.color,custom,'custom color persists while tint is off',.64)
 R.Set('statusTextAuraTint',true)
 assertColor(h.text.color,red,'active tint overrides custom health RGB',.64)
 assertColor(m.text.color,blue,'active tint also reaches the power readout')
 assertColor(h.alertText.color,red,'low-health readout uses the effective tint',settings.health.lowColor[4])
 hRule.color=green
 E.ConditionalColors.ApplySettings();advance(.11)
 assertColor(h.text.color,h.segments[1].bar.barColor,'text samples the same mid-fade color',.64)
 advance(.13);assertColor(h.text.color,green,'edited aura color reaches the existing readout',.64)

 colorSettings.debuff={enabled=true,strength=25,Magic={.4,.2,.9}}
 E.ConditionalColors.ApplySettings();advance(.24)
 local mixed={green[1]*.75+.4*.25,green[2]*.75+.2*.25,green[3]*.75+.9*.25}
 assertColor(h.text.color,mixed,'health values use the combined spell tint and debuff palette',.64)
 R.Set('segmentCount',0)
 assertColor(h.ribbons.fill.textures[1].color,mixed,'continuous fill uses the same resolved color')
 R.Preview(true);assertColor(h.text.color,mixed,'in-world preview uses the current resolved color',.64)
 R.Preview(false)
 R.Set('statusTextAuraTint',false)
 assertColor(h.text.color,custom,'turning off during an aura restores the custom color immediately',.64)
 assertColor(h.ribbons.fill.textures[1].color,mixed,'text toggle leaves the bar tint running')
 R.Set('statusTextAuraTint',true)
 now=now+6;update()
 assertColor(h.text.color,custom,'expired effects restore the custom color',.64)
 assertColor(h.alertText.color,settings.health.lowColor,'expired effects restore the warning color')
 local before=scans
 for _=1,3 do advance(.3)end
 check(scans==before,'readout colors add no aura polling')

 buffs={aura(15271)};harmful={aura(10061,'Magic')};update()
 check(m.spiritTextActive,'the Spirit Tap pulse remains active')
 assertColor(m.text.color,blue,'enabled spell tint takes precedence during the pulse')
 harmful={};update()
 assertColor(m.text.color,{1,.3,.85},'expiry restores the Spirit Tap color during the pulse')
 buffs={};update()

 UnitClass=function()return 'Druid','DRUID'end
 mRule.enabled=false
 local stored=setTint('storedReadout',2,10062,1,blue,2)
 setTint('energyReadout',2,10063,1,green,5)
 tintTestPower=3;R.HandleEvent('UNIT_DISPLAYPOWER','player')
 buffs={aura(10062),aura(10063)};harmful={}
 E.ConditionalColors.ApplySettings();update()
 assertColor(m.text.color,green,'active-form readout follows its own bar tint')
 check(m.text.text:find('|cff2666e6',1,true),'stored mana follows its own mana rule')
 R.Set('statusTextAuraTint',false);R.Set('statusTextInherit',true)
 assertColor(m.text.color,{1,.85,.12},'active-form readout restores the untinted form color')
 check(not m.text.text:find('|cff2666e6',1,true),'stored mana restores the base mana color as well')
 R.Set('statusTextAuraTint',true)
 stored.enabled=false;E.ConditionalColors.ApplySettings();advance(.24)
 check(not m.text.text:find('|cff2666e6',1,true),'removing the stored mana rule clears the inline tint')
 assertColor(m.text.color,green,'clearing stored mana leaves the active power tint intact')
 R.Set('segmentCount',20)
 check(h.text==hpText and m.text==powerText,'mode and color changes reuse the existing readouts')
 print('PASS: opt-in meter readout tints, custom and warning colors, preview, expiry, form recycling and idle behavior')
 return
end
if arg[2]=='--curve-endpoints'then
 local h,m=R.meters.health,R.meters.mana
 function frame:GetEffectiveScale()return self.scale*(self.parent and self.parent:GetEffectiveScale()or 1)end
 local function apply(key,value)check(R.Set(key,value,true),key)end
 apply('health.style',3);apply('mana.style',2)
 apply('health.visibility',1);apply('mana.visibility',1)
 apply('parallelScale',1);apply('parallelCurvature',1.4)
 apply('segmentEndGlimmer',true);apply('segmentAnimation',false)
 local function point(t,index)return t.points[index]end
 local function verifyPills(meter,horizontal,reverse,editing)
  local first,last=meter.segments[1],meter.segments[20]
  local a,b=horizontal and 4 or 5,horizontal and 5 or 4
  local sign=horizontal and -1 or 1
  local tangent=16*meter.geometry.curvature*meter.geometry.mirror*math.pi/(19*meter.geometry.spacing)
  local derivative=math.tan(.75*math.atan(tangent))
  for i,seg in ipairs({first,last})do
   local expected=i==1 and derivative or -derivative
   near(-math.tan(seg.back.resourceAngle),expected,'backdrop keeps its styled endpoint tangent')
   local fill=seg.bar.resourceTexture
   near(-math.tan(fill.resourceAngle),expected,'fill rotates with its backdrop')
   if fill:IsShown()then
    local uv=fill.coords
    local turn=horizontal and uv[2]-uv[6] or uv[3]-uv[1]
    check(turn*expected>0,'inverse UV across the filled side retains the tilt')
   end
   near(point(seg.bar,b)*sign,meter.geometry.offset,'endpoint anchors stay at the same cross coordinate')
  end
  near(point(last.bar,a)-point(first.bar,a),19*meter.geometry.spacing,'both pill caps keep their spacing')
  local filledEnd=reverse and last or first
  check(filledEnd.bar.resourceTexture:IsShown(),'the leading endpoint pill is filled')
  if not editing then check(first.bar.resourceTexture:IsShown()and last.bar.resourceTexture:IsShown(),'full live meter renders both ends')end
  check(meter.endGlimmer:IsShown()and meter.endGlimmer.parts[1].points[2]==last.bar,'end glimmer stays anchored to the outer pill')
  check(meter.text.points[2]==first.bar and meter.text.points[1]==(horizontal and 'TOPRIGHT'or 'TOP'),'readout still uses the first pill anchor')
  return derivative,-derivative
 end
 local function verifyRibbon(meter,horizontal,reverse,editing)
  local slope=16*meter.geometry.curvature*meter.geometry.mirror*math.pi/(19*meter.geometry.spacing)
  local span=19*meter.geometry.spacing/2
  local pad=meter.continuousPadding
  local offset=meter.geometry.offset
  local low,high=-span-pad,span+pad
  local first,last=ribbonEndSlopes(meter.ribbons.back)
  local fillFirst,fillLast=ribbonEndSlopes(meter.ribbons.fill)
  if meter==h and not horizontal and not editing and not reverse then
   print(('Continuous end samples (cross/along): lower %+.6f, upper %+.6f'):format(first,last))
  end
  for _,stroke in ipairs({meter.ribbons.back,meter.ribbons.fill})do
   local g=stroke.bounds
   near(horizontal and g.left or g.bottom,low,'lower cap stays at its axial limit')
   near(horizontal and g.right or g.top,high,'upper cap stays at its axial limit')
   local half=stroke.width/2
   for _,edge in ipairs({-1,1})do
    near(ribbonCrossAt(stroke,low,edge),offset-pad*slope+half*edge,'lower cap crosses the extended curve')
    near(ribbonCrossAt(stroke,high,edge),offset-pad*slope+half*edge,'upper cap crosses the extended curve')
    local before,after
    for _,joint in ipairs({-span,span})do
     local middle=ribbonCrossAt(stroke,joint,edge)
     before=(middle-ribbonCrossAt(stroke,joint-.5,edge))/.5
     after=(ribbonCrossAt(stroke,joint+.5,edge)-middle)/.5
     check(math.abs(before-after)<.005,'both sides follow a continuous tangent at the old clamp point')
    end
   end
   local lastX,lastY
   for _,tex in ipairs(stroke.textures)do
    local q=tex.resourceQuad
    if lastX then near(q.x1,lastX,'consecutive mesh x');near(q.y1,lastY,'consecutive mesh y')end
    lastX,lastY=q.x1+q.dx,q.y1+q.dy
   end
  end
  check(math.abs(first-slope)<.005 and math.abs(last+slope)<.005,'backdrop end slopes follow the analytic tangent')
  check(math.abs(fillFirst-slope)<.005 and math.abs(fillLast+slope)<.005,'fill and backdrop share the same endpoint path')
  local stroke=meter.ribbons.fill
  check(stroke.gate.resourceReverse==reverse,'continuous fill direction is preserved')
  local cap=reverse and stroke.textures[#stroke.textures]or stroke.textures[1]
  check(cap:IsShown(),'the leading cap remains drawn even in partial preview')
  local capAt=horizontal and (reverse and cap.resourceDrawRight or cap.resourceDrawLeft)
   or (reverse and cap.resourceDrawTop or cap.resourceDrawBottom)
  near(capAt,reverse and high or low,'rendered fill retains the exact cap position')
  check(not meter.endGlimmer:IsShown(),'continuous mode hides the segmented glimmer')
  check(meter.text.points[2]==meter.segments[1].bar,'continuous readout retains its pill anchor')
 end
 hp,mana=maxhp,maxmana
 for _,horizontal in ipairs({false,true})do
  for _,reverse in ipairs({false,true})do
   apply('parallelHorizontal',horizontal);apply('health.reverse',reverse);apply('mana.reverse',reverse)
   R.Set('segmentCount',20)
   local lower,upper=verifyPills(h,horizontal,reverse,false)
   verifyPills(m,horizontal,reverse,false)
   if not horizontal and not reverse then
    print(('Segmented end samples (cross/along): lower %+.6f, upper %+.6f'):format(lower,upper))
   end
   R.Preview(true);verifyPills(h,horizontal,reverse,true);verifyPills(m,horizontal,reverse,true);R.Preview(false)
   R.Set('segmentCount',0)
   verifyRibbon(h,horizontal,reverse,false);verifyRibbon(m,horizontal,reverse,false)
   R.Preview(true);verifyRibbon(h,horizontal,reverse,true);verifyRibbon(m,horizontal,reverse,true);R.Preview(false)
  end
 end
 local pooled=#frames
 for _=1,3 do
  R.Set('segmentCount',20);R.Set('segmentCount',0)
  R.Preview(true);R.Preview(false)
 end
 check(#frames==pooled,'mode and preview switches reuse existing frames')
 print('PASS: both endpoints of segmented and continuous health and power in live and preview layouts')
 return
end
if arg[2]=='--motion95'then
 local E=EpochModsStormscion
 check(not E.CountSample,'resources do not install sampling counters')
 local h=R.meters.health
 local reduced=false
 E.ReducedMotion=function()return reduced end
 R.Set('healPrediction',false)
 R.Set('mana.enabled',false)
 R.Set('segmentCount',0)
 local function frameTick(dt)
  now=now+dt
  for _,f in ipairs(frames)do local tick=f.scripts.OnUpdate;if tick then tick(f,dt)end end
 end
 local function moving()for _,f in ipairs(frames)do if f.resourceTickInstalled then return true end end end
 local function health(fraction)hp=maxhp*fraction;R.HandleEvent('UNIT_HEALTH','player')end
 for _,hz in ipairs({60,120,144})do
  health(.5);frameTick(.25)
  local gate=h.ribbons.fill.gate
  local allocated=#frames
  local counts={}
  E.CountSample=function(key)counts[key]=(counts[key]or 0)+1 end
  health(.6)
  local dt=1/hz
  for i=1,math.ceil(.2*hz)do
   local last=gate:GetValue()
   frameTick(dt)
   check(gate:GetValue()>last,'fill advances once per rendered frame at '..hz..' Hz')
   if i<math.ceil(.2*hz)then check(gate:GetValue()<.6,'fill lasts for its 200 ms duration')end
  end
  check(h.continuousValue==h.continuousTarget,'settling uses the exact current target')
  near(gate:GetValue(),.6,'endpoint at '..hz..' Hz')
  check((counts.resourceBands or 0)>0 and counts.resourceBands<4*math.ceil(.2*hz),'only changing bands get texture updates')
  check(not counts.resourceGeometry and not counts.resourceAuraScans and not counts.resourcePrediction and not counts.resourceLayouts,'movement skips geometry, scans, predictions and layout')
  check(counts.resourceTextWrites==2,'readout layers only write on the health change')
  local bands=counts.resourceBands
  frameTick(.05);frameTick(.05)
  check(not moving()and #frames==allocated and counts.resourceBands==bands,'settled meters stay idle with pooled frames')
 end
 E.CountSample=nil
 health(.7);frameTick(.06)
 local displayed=h.continuousValue
 health(.8);health(.75)
 check(h.continuousValue==displayed and h.continuousFrom==displayed,'rapid heals retarget from the displayed fill')
 frameTick(.1);near(h.continuousValue,(displayed+.75)/2,'retargeted fill uses elapsed time')
 frameTick(.1);check(h.continuousValue==h.continuousTarget,'retargeted fill reaches latest value')
 health(.65);frameTick(.04);reduced=true;frameTick(1/144)
 near(h.continuousValue,.65,'reduced motion settles in-flight fill on the next frame')
 health(.7);near(h.continuousValue,.7,'reduced motion snaps further changes')
 reduced=false
 R.Set('segmentAnimation',false)
 health(.75);near(h.continuousValue,.75,'disabled animation snaps')
 R.Set('segmentAnimation',true)
 R.Set('health.reverse',true)
 R.Set('parallelHorizontal',true)
 local stroke=h.ribbons.fill
 for _,goal in ipairs({.85,.35,.7,0,.55})do
  health(goal)
  for _=1,7 do
   frameTick(.032)
   local rects={}
   for i,t in ipairs(stroke.textures)do
    rects[i]=t:IsShown()and table.concat({t.resourceDrawLeft,t.resourceDrawBottom,t.resourceDrawRight,t.resourceDrawTop},',')or false
   end
   stroke.lastBounds=nil;R.LaneAPI.Draw(stroke)
   for i,t in ipairs(stroke.textures)do
    local full=t:IsShown()and table.concat({t.resourceDrawLeft,t.resourceDrawBottom,t.resourceDrawRight,t.resourceDrawTop},',')or false
    check(full==rects[i],'moving edge matches a full crop on reversed horizontal art')
   end
  end
 end

 local amount,queries,callbacks=900,0,{}
 local lib={ALL_HEALS=15,GetHealAmount=function()queries=queries+1;return amount end,GetHealModifier=function()return 1 end,
  RegisterCallback=function(_,event,fn)callbacks[event]=fn end,UnregisterAllCallbacks=function()wipe(callbacks)end}
 LibStub={GetLibrary=function()return lib end}
 UnitGUID=function()return'player-guid'end
 health(.5);frameTick(.3)
 R.Set('healPrediction',true);frameTick(.3)
 local ribbon=h.ribbons.prediction.gate
 check(ribbon:IsShown()and not moving(),'static forecast does not keep OnUpdate active')
 local before=queries
 R.HandleEvent('UNIT_HEALTH','player');frameTick(.05)
 check(queries==before,'unchanged health skips prediction query')
 callbacks.HealComm_ModifierChanged(R,'HealComm_ModifierChanged','another-guid')
 check(queries==before,'another unit does not invalidate the forecast')
 amount=0;callbacks.HealComm_HealStopped()
 health(.65)
 before=queries
 check(ribbon:IsShown(),'health event preserves the just-landed forecast')
 for _=1,24 do
  frameTick(1/120)
  -- The forecast's lower edge moves in the opposite direction from a
  -- conventional fill. A partial update must match a fresh full draw.
  if ribbon:IsShown()then
   local predicted=h.ribbons.prediction
   local function crop(t)
    return t:IsShown()and table.concat({t.resourceDrawLeft,t.resourceDrawBottom,t.resourceDrawRight,t.resourceDrawTop},',')or false
   end
   local beforeDraw={}
   for i,t in ipairs(predicted.textures)do beforeDraw[i]=crop(t)end
   predicted.lastBounds=nil;R.LaneAPI.Draw(predicted)
   for i,t in ipairs(predicted.textures)do check(crop(t)==beforeDraw[i],'forecast edge matches full crop')end
  end
 end
 check(not ribbon:IsShown()and queries==before,'handoff tracks the fill without querying HealComm and clears at its target')
 R.Set('healPrediction',false)
 frameTick(.1)
 check(not next(callbacks)and not moving(),'disabled prediction unsubscribes and the update handler sleeps')
 print('PASS: continuous motion at 60, 120 and 144 Hz, reduced motion, idle work and prediction handoff')
 return
end
if arg[2]=='--low-segment-warning'then
 local h,m=R.meters.health,R.meters.mana
 local function advance(dt)now=now+dt;R.Tick(dt)end
 local hb,mb=h.segments[1].bar,m.segments[1].bar
 local hback,mback=h.segments[1].back,m.segments[1].back
 local hbase,mBase=hback.color[4],mback.color[4]
 local function checkSpent(bar,description)
  check(bar.resourceFadeAlpha>0 and bar.resourceFadeAlpha<1,description..' is fading out')
  local art=bar.resourceTransitionTexture or bar.resourceTexture
  near(art:GetAlpha()*bar:GetAlpha(),math.min(bar.resourceFadeAlpha,bar:GetAlpha()),description..' uses one combined opacity')
 end
 local spentHealth=h.segments[10].bar
 check(not h.alertAnimation:IsPlaying() and not m.alertAnimation:IsPlaying(),'healthy meters do not schedule text pulses')
 hp=maxhp*.2;R.HandleEvent('UNIT_HEALTH','player');advance(.10)
 checkSpent(spentHealth,'spent health segment')
 check(h.alertAnimation:IsPlaying() and not m.alertAnimation:IsPlaying(),'the text animation starts only on the low meter')
 advance(.1925)
 check(hb:GetAlpha()<.10 and mb:GetAlpha()==1,'only low health segments flash strongly')
 near(hback:GetAlpha(),hb:GetAlpha(),'filled and empty health art flash together')
 near(hback.color[4],hbase,'preserve the configured health backdrop opacity')
 near(mback:GetAlpha(),1,'mana track stays steady during a health flash')
 advance(.2925);near(hb:GetAlpha(),1,'first pulse returns to full opacity after 585 ms')
 check(not spentHealth.resourceTexture:IsShown()and not spentHealth.resourceTransitionTexture:IsShown(),'second pulse cannot revive spent fill')
 advance(.2925);check(hb:GetAlpha()<.10 and hback:GetAlpha()<.10,'second pulse flashes fill and track together')
 advance(.2925);near(hb:GetAlpha(),1,'second pulse returns to full opacity')
 advance(.2925);check(hb:GetAlpha()<.10 and hback:GetAlpha()<.10,'third pulse extends the warning')
 advance(.32);near(hb:GetAlpha(),1,'the warning ends after three pulses')
 near(hback:GetAlpha(),1,'health track also returns to full opacity')
 hp=maxhp*.19;R.HandleEvent('UNIT_HEALTH','player');advance(.16)
 near(hb:GetAlpha(),1,'remaining below the threshold does not restart the pulse')
 hp=maxhp*.3;R.HandleEvent('UNIT_HEALTH','player')
 check(not h.alertAnimation:IsPlaying() and h.alertPulse:GetAlpha()==1,'recovery releases the text animation and restores opacity')
 mana=maxmana*.09;R.HandleEvent('UNIT_MANA','player');advance(.10)
 checkSpent(m.segments[10].bar,'spent mana segment')
 advance(.1925)
 check(mb:GetAlpha()<.10 and hb:GetAlpha()==1,'mana pulses independently')
 near(mback:GetAlpha(),mb:GetAlpha(),'filled and empty mana art flash together')
 near(mback.color[4],mBase,'preserve the configured mana backdrop opacity')
 R.Set('mana.lowFlash',false);near(mb:GetAlpha(),1,'the existing warning toggle cancels the segment flash')
 near(mback:GetAlpha(),1,'turning off the warning also restores the mana track')
 hp=maxhp*.1;R.HandleEvent('UNIT_HEALTH','player');advance(.24)
 check(hb:GetAlpha()<.62,'health warning re-arms after recovery')
 R.Set('enabled',false);near(hb:GetAlpha(),1,'disabling clears the flash')
 near(hback:GetAlpha(),1,'disabling clears the backdrop flash')
 print('Low resource segments: threshold crossing, independent meters, bounded flash and toggle cleanup passed');os.exit(0)
end
if arg[2]=='--status-text'then
 check(settings.statusTextInherit==true,'all readouts inherit by default')
 local h,m=R.meters.health,R.meters.mana
 for _,kind in ipairs({'health','mana'})do
  local meter=R.meters[kind]
  for i=1,3 do near(meter.text.color[i],settings[kind].color[i],'default segment color')end
 end
 local x,y,scale=settings.parallelX,settings.parallelY,settings.parallelScale
 R.Set('health.textColor',{.7,.2,.8,.9});R.Set('mana.textColor',{.3,.9,.7,.8})
 R.Set('statusTextInherit',false)
 for _,kind in ipairs({'health','mana'})do for i=1,4 do near(R.meters[kind].text.color[i],settings[kind].textColor[i],'independent custom color')end end
 R.Set('statusTextInherit',true);R.Set('health.color',{.8,.4,.2,1})
 for i=1,3 do near(h.text.color[i],settings.health.color[i],'segment color follows live edits')end
 R.Set('statusTextInherit',false);near(h.text.color[1],.7,'custom choice survives switching')
 check(settings.parallelX==x and settings.parallelY==y and settings.parallelScale==scale,'text changes preserve geometry')
 local section
 for _,s in ipairs(R.schema.sections)do
  if s.id=='status_text'then section=s end
  if s.id=='health'or s.id=='mana'then for _,f in ipairs(s.fields)do check(not f.key:find('textColor'),'retired duplicate controls')end end
 end
 check(section and #section.fields==5,'one mode, a spell-tint toggle and three color pickers')
 print('Unified status text: inherited defaults, per-meter custom colors, live updates, persistence and unchanged geometry');os.exit(0)
end
if arg[2]=='--comet-width'then
 R.Preview(true)
 local m=R.meters[settings.castLocation==1 and 'health'or 'mana']
 local scale,x,y=settings.parallelScale,settings.parallelX,settings.parallelY
 R.Set('castSparkSize',100)
 for _,width in ipairs({3,6,10,4.5})do
  R.Set('castWidth',width);now=now+.04;R.Tick(.04)
  local p=assert(R.CastFX.pools[m]);local size=width
  near(p.head:GetWidth(),size*1.1,'comet tip follows cast width')
  near(p.halo:GetWidth(),size*1.25,'halo follows cast width')
  near(p.tail[1]:GetWidth(),size,'trail follows cast width')
  check(p.head:GetHeight()<p.head:GetWidth() or width<4,'flat cross-bar glow has no tall spike')
 end
 for _,section in ipairs(R.schema.sections)do for _,f in ipairs(section.fields)do
  assert(f.key~='castSparkSize'and f.key~='castSparkOpacity'and f.key~='castTrailLength','separate comet tweaking removed')
 end end
 assert(settings.parallelScale==scale and settings.parallelX==x and settings.parallelY==y,'group layout preserved')
 print('Comet width linkage: tip/halo/trail resize with bar, old size override ignored, separate tweaking removed, layout unchanged');os.exit(0)
end
if arg[2]=='--mana-timer-lanes'then
 local m=R.meters.mana
 local function points(q)
  return {{q.x1-q.nx,q.y1-q.ny},{q.x1+q.dx-q.nx,q.y1+q.dy-q.ny},{q.x1+q.dx+q.nx,q.y1+q.dy+q.ny},{q.x1+q.nx,q.y1+q.ny}}
 end
 local function intersects(a,b)
  if a.right<=b.left or b.right<=a.left or a.top<=b.bottom or b.top<=a.bottom then return false end
  local ap,bp=points(a),points(b)
  for _,poly in ipairs({ap,bp})do for i=1,4 do
   local p,q=poly[i],poly[i%4+1];local nx,ny=q[2]-p[2],p[1]-q[1]
   local amin,amax,bmin,bmax=math.huge,-math.huge,math.huge,-math.huge
   for j=1,4 do
    local av=ap[j][1]*nx+ap[j][2]*ny;local bv=bp[j][1]*nx+bp[j][2]*ny
    amin=math.min(amin,av);amax=math.max(amax,av);bmin=math.min(bmin,bv);bmax=math.max(bmax,bv)
   end
   if amax<=bmin or bmax<=amin then return false end
  end end
  return true
 end
 local function verify()
  local s,f=m.timers.spirit.live,m.timers.fsr.live
  near(s.extraOffset-s.width/2,1,'Spirit Tap facing edge stays fixed')
  near(f.extraOffset+f.width/2,-1,'FSR facing edge stays fixed')
  for _,a in ipairs(s.textures)do for _,b in ipairs(f.textures)do
   assert(not intersects(a.resourceQuad,b.resourceQuad),'Mana timer strips overlap: '..tostring(settings.parallelHorizontal)..':'..settings.manaTimerSide..':'..settings.parallelDirection..':'..s.width..':'..f.width)
  end end
  local preview=m.timers.spirit.preview
  near(preview.extraOffset,s.extraOffset,'preview shares the same separate lane')
 end
 for _,horizontal in ipairs({false,true})do for _,side in ipairs({1,2})do for _,direction in ipairs({1,2})do
  R.Set('parallelHorizontal',horizontal,true);R.Set('manaTimerSide',side,true);R.Set('parallelDirection',direction,true)
  R.Set('parallelCurvature',4,true)
  for _,widths in ipairs({{1,1},{4,2},{12,1},{1,12},{12,12}})do
   R.Set('manaSpiritWidth',widths[1],true);R.Set('manaRuleWidth',widths[2],true);R.ApplySettings();verify()
  end
 end end end
 print('Mana timer lanes: no quad intersections across widths, both orientations/sides/directions; fixed opposing growth edges and preview parity');os.exit(0)
end
if arg[2]=='--mana-timer-style'then
 local m=R.meters.mana
 local spirit,rule=m.timers.spirit,m.timers.fsr
 near(settings.manaSpiritWidth,4,'Spirit Tap keeps old width by default')
 near(settings.manaRuleWidth,2,'FSR keeps old width by default')
 local priorX,priorY,priorScale=settings.parallelX,settings.parallelY,settings.parallelScale
 R.Set('manaSpiritWidth',6.5);R.Set('manaRuleWidth',3.5)
 R.Set('manaSpiritColor',{.2,.8,.4});R.Set('manaRuleColor',{.9,.4,.1})
 R.Set('manaSpiritOpacity',45);R.Set('manaRuleOpacity',25)
 for _,stroke in ipairs({spirit.live,spirit.preview})do
  near(stroke.width,6.5,'live and preview Spirit Tap width')
  near(stroke.clip:GetAlpha(),.45,'Spirit Tap opacity')
  for _,t in ipairs(stroke.textures)do near(t.color[1],.2,'Spirit Tap red');near(t.color[2],.8,'Spirit Tap green');near(t.color[3],.4,'Spirit Tap blue')end
 end
 near(rule.live.width,3.5,'FSR independent width');near(rule.live.clip:GetAlpha(),.25,'FSR independent opacity')
 for _,t in ipairs(rule.live.textures)do near(t.color[1],.9,'FSR red');near(t.color[2],.4,'FSR green');near(t.color[3],.1,'FSR blue')end
 R.Set('manaRuleOpacity',0);near(rule.live.clip:GetAlpha(),0,'zero opacity supported')
 near(spirit.live.clip:GetAlpha(),.45,'FSR changes leave Spirit Tap opacity alone')
 check(settings.parallelX==priorX and settings.parallelY==priorY and settings.parallelScale==priorScale,'appearance controls do not change resource layout')
 local sections,keys={},{}
 for index,section in ipairs(R.schema.sections)do
  sections[section.title]=index
  for _,f in ipairs(section.fields)do assert(not keys[f.key],'duplicate control: '..f.key);keys[f.key]=section.title end
 end
 assert(sections['Mana: Five-second rule']==sections['Mana meter']+1 and sections['Mana: Spirit Tap']==sections['Mana meter']+2,'dedicated timer sections immediately below mana')
 assert(keys['manaSpiritOpacity']=='Mana: Spirit Tap' and keys['manaRuleOpacity']=='Mana: Five-second rule' and keys['mana.spiritTapText']=='Mana: Spirit Tap','all relevant controls organized with timer')
 print('Mana timer appearance: independent live/preview widths RGB/opacity, defaults and layout retained, dedicated sections');os.exit(0)
end
if arg[2]=='--spirit-text'then
 local m,h=R.meters.mana,R.meters.health
 check(settings.mana.spiritTapText==true,'Spirit Tap mana readout override defaults on')
 local normal={unpack(m.text.color)};local hpColor={unpack(h.text.color)}
 local size=m.text.fontSize;local font=m.text.fontPath;local scale=m.root:GetScale();local x,y=settings.parallelX,settings.parallelY
 R.Set('mana.spiritTapLine',false)
 buffs={{id=15271,duration=15,expires=now+15}}
 R.HandleEvent('UNIT_AURA','player')
 check(m.spiritTextActive and m.text.color[1]==1 and m.text.color[2]==.3 and m.text.color[3]==.85,'real Spirit Tap makes mana text magenta even if timer line disabled')
 near(m.text:GetAlpha(),.5,'idle Spirit Tap readout stays at50percent')
 now=now+.125;R.Tick(.125);near(m.text:GetAlpha(),.5,'no free-running pulse without a mana gain')
 mana=mana+100;R.HandleEvent('UNIT_MANA','player')
 check(m.spiritTextPulseStarted,'real mana gain triggers pulse')
 now=now+.125;R.Tick(.125);near(m.text:GetAlpha(),.75,'halfway to full opacity')
 now=now+.125;R.Tick(.125);near(m.text:GetAlpha(),1,'full opacity at250ms');near(m.text.textHeight,size*1.33,'pulse peak is33percent larger')
 now=now+.125;R.Tick(.125);near(m.text:GetAlpha(),.75,'smooth return leg')
 now=now+.125;R.Tick(.125);near(m.text:GetAlpha(),.5,'50percent again after next250ms');near(m.text.textHeight,size,'pulse returns to original text height')
 check(not m.spiritTextPulseStarted,'one pulse completes and stops')
 mana=mana-50;R.HandleEvent('UNIT_MANA','player');check(not m.spiritTextPulseStarted,'mana spending does not trigger pulse')
 R.HandleEvent('UNIT_MANA','player');check(not m.spiritTextPulseStarted,'duplicate unchanged mana event does not trigger pulse')
 mana=mana+50;R.HandleEvent('UNIT_MANA','player');now=now+.125;R.Tick(.125)
 local alpha=m.text:GetAlpha();local height=m.text.textHeight
 mana=mana+50;R.HandleEvent('UNIT_MANA','player')
 near(m.text:GetAlpha(),alpha,'rapid mana gain retargets without opacity jump');near(m.text.textHeight,height,'rapid gain retargets without size jump')
 now=now+.25;R.Tick(.25);near(m.text.textHeight,size*1.33,'retargeted tick still reaches33percent peak')

 check(m.text.fontSize==size and m.text.fontPath==font and m.root:GetScale()==scale and settings.parallelX==x and settings.parallelY==y,'font size, position and scale unchanged')
 for i=1,4 do near(h.text.color[i],hpColor[i],'health text color unchanged')end
 R.Set('mana.spiritTapText',false)
 check(not m.spiritTextActive,'toggle disables active override')
 for i=1,4 do near(m.text.color[i],normal[i],'normal readout color restored')end
 near(m.text:GetAlpha(),1,'normal alpha restored');near(m.text.textHeight,size,'normal size restored')
 R.Set('mana.spiritTapText',true);check(m.spiritTextActive,'toggle reapplies during active buff')
 mana=100;R.HandleEvent('UNIT_MANA','player')
 near(m.alertGate:GetAlpha(),0,'low-mana warning cannot mask Spirit Tap color/pulse')
 check(m.text:GetAlpha()>=.5 and m.text.color[2]==.3,'low mana keeps magenta readout readable')
 buffs={};R.HandleEvent('UNIT_AURA','player')
 check(not m.spiritTextActive,'buff removal clears override immediately')
 near(m.alertGate:GetAlpha(),1,'normal low-mana warning returns')
 for i=1,4 do near(m.alertText.color[i],settings.mana.lowColor[i],'original warning color restored')end
 mana=3000;R.HandleEvent('UNIT_MANA','player')
 buffs={{id=15271,duration=1,expires=now+1}};R.HandleEvent('UNIT_AURA','player')
 now=now+1.01;R.Tick(.04);check(not m.spiritTextActive,'expiration clears even without aura event')
 buffs={{id=15271,duration=15,expires=now+15}};R.HandleEvent('UNIT_AURA','player')
 mana=mana+50;R.HandleEvent('UNIT_MANA','player');now=now+.25;R.Tick(.25)
 R.Set('enabled',false);check(not m.spiritTextActive and not m.spiritTextPulseStarted,'module disable clears animation');near(m.text.textHeight,size,'disable restores base text size')
 print('Resource Spirit Tap text passed: defaulton toggle, real buff independent of timerline, magenta mana-gain pulse50..100percent/size133peak250mslegs, no position/basefont/scale changes, health untouched, toggle/removal/expiry/disable restoration and lowmana override');os.exit(0)
end
if arg[2]=='--cast-readout'then
 local m=R.meters.mana
 cast={now,now+2.5};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal','Rank1',1)
 cast.rank='Rang 12'
 assert(select(5,R.ReadActiveCast())=='12'and select(6,R.ReadActiveCast())=='icon')
 cast.rank='Shapeshift'
 assert(select(5,R.ReadActiveCast())==nil)
 cast.rank=nil
 local text=assert(m.cast.timeText,'readout created on first cast')
 check(text.text=='3'and text:IsShown(),'whole seconds above one second')
 near(text.fontSize,m.text.fontSize,'same shared resource font size');check(text.fontPath==m.text.fontPath,'same Iosevka font')
 now=now+1.6;R.Tick(1/144);check(text.text=='0.9','tenths below one second')
 local point=text.points;check(point[2]==m.root,'readout follows cast group position')
 local before=m.cast.gate:GetValue();now=now+1/144;R.Tick(1/144);check(m.cast.gate:GetValue()>before,'countdown does not throttle every-frame cast motion')
 cast=nil;R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal','Rank1',1);check(not text:IsShown(),'interrupt hides stale countdown')
 now=now+1;R.Tick(.04)
 R.Set('castSpark',false);R.Set('castResultFlash',false)
 channel={now,now+1.5};R.HandleEvent('UNIT_SPELLCAST_CHANNEL_START','player','Channel','Rank1',2)
 assert(select(4,R.ReadActiveCast())and select(5,R.ReadActiveCast())=='1')
 now=now+.9;R.Tick(.03);check(text.text=='0.6'and text:IsShown(),'channel countdown works without spark or result effects')
 R.Set('mana.textEnabled',false);check(not text:IsShown(),'shared readout toggle is honored')
 R.Set('mana.textEnabled',true);check(text:IsShown(),'toggle restores countdown during cast')
 R.Set('parallelHorizontal',true);check(text.points[1]=='TOPRIGHT','horizontal placement follows the first line of the cast readout')
 local fontCount=#fonts
 for i=1,15 do now=now+.01;R.Tick(.01)end
 check(#fonts==fontCount and m.cast.timeText==text,'countdown reuses one font string')
 R.Set('enabled',false);check(not text:IsShown(),'master disable clears readout')
 print('Cast readout: seconds/tenths,shared styling,casts/channels,interrupt/disable,orientation,pooling and every-frame motion passed');os.exit(0)
end
if arg[2]=='--cast-color'then
 local m=R.meters.mana
 local options=colorSettings.rules.cast
 R.Set('castSpark',true)
 check(options.enabled and options.spell=='10060'and not options.target,'saved cast rule migrates into shared colors')
 local function tintMatches(expected,message)
  local color=m.cast.textures[1].color
  for i=1,3 do near(color[i],expected[i],message)end
  local text=m.cast.timeText
  if text and text:IsShown()then for i=1,3 do near(text.color[i],expected[i],message..' text')end end
 end
 local function step(dt)now=now+dt;R.Tick(dt)end
 local function aura(id)
  buffs=id and{{id=id,duration=5,expires=now+5}}or{}
  R.HandleEvent('UNIT_AURA','player')
 end
 cast={now,now+3};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal','Rank1',1)
 tintMatches(settings.castColor,'unbuffed cast starts in normal color')
 aura(14751);step(.24);tintMatches(settings.castColor,'unrelated buff does not tint')
 local initial=m.cast.gate:GetValue()
 aura(10061);step(.11)
 check(m.cast.textures[1].color[1]<settings.castColor[1]and m.cast.textures[1].color[1]>.19,'buff arrival fades the fill color')
 step(.13);tintMatches(options.color,'same localized buff name matches its rank')
 check(m.cast.gate:GetValue()>initial,'repainting keeps cast timing')
 near(m.cast.textures[1].color[4],settings.castColor[4],'keep lane opacity')
 aura();step(.24);tintMatches(settings.castColor,'buff expiry restores base while cast remains active')
 cast=nil;R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal','Rank1',1)
 check(R.CastFX.result and not m.cast.timeText:IsShown(),'interrupt result retained')
 step(1)
 aura(10060);step(.24)
 channel={now,now+2};R.HandleEvent('UNIT_SPELLCAST_CHANNEL_START','player','Channel','Rank1',2)
 tintMatches(options.color,'selected buff tints unrelated channeled spell')
 options.enabled=false;R.ApplySettings();step(.24);tintMatches(settings.castColor,'turning off restores color during a channel')
 check(m.cast.gate:IsShown(),'toggling the rule retains the channel')
 print('Resources cast color: buff/rank matching, migration, midcast fade without reset, channels, alpha and interrupt behavior');os.exit(0)
end
if arg[2]=='--cast-smooth'then
 cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal','Rank1',1)
 local gate=R.meters.mana.cast.gate;local previous=gate:GetValue()
 for i=1,24 do
  now=now+1/144;R.Tick(1/144)
  check(gate:GetValue()>previous,'cast fill must advance on every 144Hz frame')
  near(gate:GetValue(),(now-cast[1])/2,'per-frame cast stays on real spell timeline')
  previous=gate:GetValue()
 end
 cast=nil;R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal','Rank1',1)
 check(R.CastFX.result,'interruption result animation retained')
 local color=R.meters.mana.cast.textures[1].color;previous=color[4]
 for i=1,8 do
  now=now+1/144;R.Tick(1/144)
  local alpha=R.meters.mana.cast.textures[1].color[4]
  check(alpha<previous,'cast result effect must fade on every rendered frame');previous=alpha
 end
 print('CPA cast motion passed: every-frame fill and result animation at144Hz with exact native timeline');os.exit(0)
end
if arg[2]=='--pill-crop'then
 hp=1000;maxhp=1000;mana=1000;maxmana=1000
 R.Set('health.visibility',1);R.Set('mana.visibility',1)
 hp=975;mana=975;R.HandleEvent('UNIT_HEALTH','player');R.HandleEvent('UNIT_MANA','player')
 now=now+.21;R.Tick(.04)
 for _,m in pairs(R.meters)do
  local bar=m.segments[20].bar;local t=bar.resourceTexture
  near(bar.resourceVisualFraction,.5,'1000max20pills25spent leaves exactly half top pill')
  near(t:GetWidth(),bar:GetWidth()/2,'partial pill loses width rather than height')
  near(t:GetHeight(),bar:GetHeight(),'vertical thickness preserved throughout partial depletion')
  near(t.points[4],-bar:GetWidth()/4,'right-to-left clipping keeps left half anchored')
 end
 hp=950;mana=950;R.HandleEvent('UNIT_HEALTH','player');R.HandleEvent('UNIT_MANA','player')
 now=now+.21;R.Tick(.04)
 for _,m in pairs(R.meters)do check(not m.segments[20].bar.resourceTexture:IsShown(),'50spent removes one whole pill after fade')end
 hp=975;mana=975;R.HandleEvent('UNIT_HEALTH','player');R.HandleEvent('UNIT_MANA','player')
 now=now+.21;R.Tick(.04)
 for _,m in pairs(R.meters)do
  local bar=m.segments[20].bar
  near(bar.resourceTexture:GetWidth(),bar:GetWidth()/2,'regaining25 restores a half-width pill')
  near(bar.resourceTexture:GetHeight(),bar:GetHeight(),'gain never fills a vertical thickness fragment')
 end
 print('CPA pill crop passed:1000max20pills25loss/gain gives half-width vertical cut on both health and mana,50loss removes onepill');os.exit(0)
end
if arg[2]=='--ribbon-alignment'then
 local function verify()
  for _,m in pairs(R.meters)do
   local horizontal=m.geometry.horizontal
   local first=m.segments[1].bar.points;local last=m.segments[20].bar.points
   local minExpected=(horizontal and first[4]or first[5])-m.segmentEndPadding
   local maxExpected=(horizontal and last[4]or last[5])+m.segmentEndPadding
   check(#m.cast.sparkStroke.textures==0,'superseded flat spark allocates no unused textures')
   local lines={m.cast,m.cast.track}
   for _,timer in pairs(m.timers)do if timer.live then lines[#lines+1]=timer.live end;if timer.preview then lines[#lines+1]=timer.preview end end
   for _,line in ipairs(lines)do
    local low,high=math.huge,-math.huge
    for _,texture in ipairs(line.textures)do local q=texture.resourceQuad
     low=math.min(low,horizontal and q.left or q.bottom);high=math.max(high,horizontal and q.right or q.top)
    end
    near(low,minExpected,'all ribbon bottom/left edges align to outermost pill')
    near(high,maxExpected,'all ribbon top/right edges align to outermost pill')
   end
  end
 end
 local x,y,scale=settings.parallelX,settings.parallelY,settings.parallelScale
 verify();R.Set('castWidth',10);verify();R.Set('parallelHorizontal',true);verify()
 check(settings.parallelX==x and settings.parallelY==y and settings.parallelScale==scale,'ribbon alignment preserves resource group position/scale')
 print('CPA ribbon alignment passed: cast/track and aura/FSR paths share pill edges at varied widths and vertical/horizontal layouts');os.exit(0)
end
if arg[2]=='--segment-animation'then
 -- Preserve the original animation regression with tints disabled; the
 -- recovered14-case tint suite verifies the split-slice rendering separately.
 R.Set('segmentTint',false)
 local h,m=R.meters.health,R.meters.mana
 R.Set('health.visibility',1);R.Set('mana.visibility',1)
 local bar=h.segments[15].bar
 near(bar.resourceVisualFraction,.4,'initial fractional pill snaps to actual resource')
 hp=4230;R.HandleEvent('UNIT_HEALTH','player')
 near(bar.resourceValue,70.5,'authoritative resource updates immediately')
 near(bar.resourceVisualFraction,.4,'partial loss begins at currently displayed crop')
 now=now+.1;R.Tick(.04);near(bar.resourceVisualFraction,.25,'user200ms smoothstep partial midpoint')
 now=now+.101;R.Tick(.04);near(bar.resourceVisualFraction,.1,'partial loss reaches exact target')
 local lost=h.segments[14].bar
 hp=3000;R.HandleEvent('UNIT_HEALTH','player')
 check(lost.resourceTexture:IsShown(),'whole lost pill remains visible at start of fade')
 now=now+.1;R.Tick(.04);near(lost.resourceTexture:GetAlpha(),.5,'whole pill fades halfway without instant removal')
 now=now+.101;R.Tick(.04);check(not lost.resourceTexture:IsShown(),'lost pill hides when fade completes')
 hp=4200;R.HandleEvent('UNIT_HEALTH','player')
 near(lost.resourceTexture:GetAlpha(),0,'new health pill fades in')
 now=now+.1;R.Tick(.04);near(lost.resourceTexture:GetAlpha(),.5,'new health pill smooth midpoint')
 hp=3900;R.HandleEvent('UNIT_HEALTH','player')
 near(lost.resourceTexture:GetAlpha(),.5,'damage during gain retargets from current opacity')
 now=now+.05;R.Tick(.04)
 hp=4100;R.HandleEvent('UNIT_HEALTH','player')
 check(lost.resourceTexture:GetAlpha()>0 and lost.resourceTexture:GetAlpha()<.5,'healing interrupts loss without opacity snap')
 local started=R.segmentAnimations[lost].started
 R.HandleEvent('UNIT_AURA','player');near(R.segmentAnimations[lost].started,started,'unchanged resource events do not restart animations')
 now=now+.2;R.Tick(.04);near(lost.resourceVisualFraction,2/3,'retargeted partial heal finishes correctly')
 local gain=m.segments[16].bar
 mana=4800;R.HandleEvent('UNIT_MANA','player');near(gain.resourceTexture:GetAlpha(),0,'mana regeneration also fades new pills in')
 now=now+.1;R.Tick(.04);near(gain.resourceTexture:GetAlpha(),.5,'mana gain smooth midpoint')
 now=now+.101;R.Tick(.04);near(gain.resourceTexture:GetAlpha(),1,'mana gain completes')
 check(not next(R.segmentAnimations)and not R.TickSegments(now),'segment animator sleeps when settled')
 R.Set('health.visibility',3);hp=6000;R.HandleEvent('UNIT_HEALTH','player')
 check(h.visual:GetAlpha()>0,'healing to full remains visible long enough to animate')
 now=now+.14;R.Tick(.04);check(h.visual:GetAlpha()>0 and h.visual:GetAlpha()<1,'actual meter fades through intermediate opacity')
 now=now+.26;R.Tick(.04);near(h.visual:GetAlpha(),0,'original full-health OOC hide policy resumes after short fade')
 hp=3000;R.HandleEvent('UNIT_HEALTH','player');near(h.visual:GetAlpha(),0,'actual damage reveal starts from hidden opacity')
 now=now+.1;R.Tick(.04);check(h.visual:GetAlpha()>0 and h.visual:GetAlpha()<1,'actual damage reveal fades in')
 now=now+.11;R.Tick(.04);near(h.visual:GetAlpha(),1,'actual reveal completes')
 R.Set('segmentAnimation',false);hp=3000;R.HandleEvent('UNIT_HEALTH','player')
 near(h.segments[15].bar.resourceVisualFraction,0,'optional animation switch snaps to correct actual resource')
 check(not next(R.segmentAnimations),'disabled animation has no pending work')
 R.Set('segmentAnimation',true);hp=4200;R.HandleEvent('UNIT_HEALTH','player');R.Set('enabled',false)
 check(not next(R.segmentAnimations)and not h.root:IsShown(),'module disable cancels animations and hides frames')
 print('CPA resource animation passed: user200ms fade/crop, health/mana gain/loss, rapid retarget, immediate amounts, full OOC fade, settings/disable cleanup and idle sleep');os.exit(0)
end
if arg[2]=='--cold-start'then
 local m=R.meters.mana
 m.cast.gate:SetMinMaxValues(0,1);m.cast.gate:SetValue(1);m.cast.gate:Hide()
 check(m.cast.textures[96]:IsShown(),'reproduce a stale full ribbon hidden during OOC idle')
 cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
 near(m.cast.gate:GetValue(),0,'first OOC cast initializes progress before any animation tick')
 for _,t in ipairs(m.cast.textures)do check(not t:IsShown(),'stale full fill cropped before cast gate becomes visible')end
 now=now+.5;R.HandleEvent('UNIT_SPELLCAST_DELAYED','player','Heal')
 near(m.cast.gate:GetValue(),.25,'refresh uses actual elapsed time and does not reset a live cast')
 cast=nil;cast=nil -- genuine terminal event: native casting API has stopped
R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal');now=now+1;R.Tick(.04)
 channel={now,now+2};R.HandleEvent('UNIT_SPELLCAST_CHANNEL_START','player','Channel')
 near(m.cast.gate:GetValue(),0,'channel startup also initialized without a frame delay')
 check(not m.cast.textures[96]:IsShown(),'channel never exposes a stale full fill')
 print('CPA resource cold-start passed: OOC stale full fill, immediate crop, delayed refresh and channel initialization');os.exit(0)
end
if arg[2]=='--custom-position'then
 check(settings.parallelX==123 and settings.parallelY==44 and settings.parallelScale==.8 and settings.parallelDistance==200,'manual positions survive compact-default migration')
 print('CPA resource manual layout preserved');os.exit(0)
end
if arg[2]=='--export'then
 local function json(v)
  local t=type(v)
  if t=='nil'then return'null'end
  if t=='boolean'or t=='number'then return tostring(v)end
  if t=='string'then return '"'..v:gsub('\\','\\\\'):gsub('"','\\"'):gsub('\n','\\n'):gsub('\r','\\r')..'"'end
  check(t=='table','JSON data only')
  local n=0;for _ in pairs(v)do n=n+1 end
  local array=n>0 and#v==n
  local parts={}
  if array then for i=1,n do parts[#parts+1]=json(v[i])end;return'['..table.concat(parts,',')..']'end
  local keys={};for k in pairs(v)do keys[#keys+1]=k end;table.sort(keys)
  for _,k in ipairs(keys)do parts[#parts+1]=json(k)..':'..json(v[k])end
  return'{'..table.concat(parts,',')..'}'
 end
 local out=assert(io.open(assert(arg[3]),'wb'))
 out:write(json({module='resources',defaults=R.GetSettings(),schema=R.schema,
  settings_provenance='Recovered stage defaults; source Forever saved backup predates ResourceHUD. Latest user ResourceHUD saved settings not recovered.',
  source='resources-source/ResourceHUD.lua',
  inherited_shield_style={fontSize=14,outline='thick',textScale=80},
  original_client_apis={'UnitHealth','UnitHealthMax','UnitMana','UnitManaMax','UnitCastingInfo','UnitChannelInfo','UnitBuff'},
  native_rendering_limit='Modern quad/clipping/rotation rendered with scoped inverse UV rectangles; requires actual-client visual verification.'}))
 out:write('\n');out:close();print('exported resource schema and initialized stage defaults');os.exit(0)
end
local h,m=R.meters.health,R.meters.mana
check(h and m,'both meters created')
check(#h.segments==20 and# m.segments==20,'source 20-segment default')
check(settings.layoutStyle==nil and settings.parallelOpposite==nil and settings.health.curvature==nil,'alternate layout and unused individual geometry removed')
near(settings.parallelScale,.55,'compact initial size');near(settings.parallelY,0,'centered around player')
check(h.geometry.mirror==1 and m.geometry.mirror==-1,'mana faces out left, health out right')
for i=1,20 do
 local hp,mp=h.segments[i].bar.points,m.segments[i].bar.points
 check(hp[4]>0 and mp[4]<0 and hp[4]-mp[4]>settings.health.width,'default mana-left health-right segments cannot overlap')
 if i>1 then near(hp[5]-h.segments[i-1].bar.points[5],9,'opposite curves retain exact PSV9-unit pill spacing')end
end
check(h.text.fontPath:find('Iosevka',1,true),'Iosevka everywhere')
check(h.text.fontSize==14 and h.text.flags=='THICKOUTLINE'and m.text.fontSize==14,'shield-sized readouts without80percent shrink')
for i=1,3 do near(m.text.color[i],settings.mana.color[i],'mana readout inherits segment color')end
check(h.segments[1].bar.resourceTexture.texture:find('EpochModsStormscion\\Media\\Shield',1,true),'same prefiltered rounded pill art as shield visualizer')
local pillHeight=h.segments[1].bar:GetHeight()
near(9*.55-pillHeight*.75*.55,1,'one extra visible body pixel reduces default gap2to1 without changing centers')
near(m.cast.track.textures[1].color[1],.12,'cast backdrop dark gray')
near(m.cast.track.textures[1].color[2],.12,'cast backdrop has no green tint')
near(m.cast.track.textures[1].color[4],.5,'cast backdrop original33550percent opacity')
check(settings.castColor[1]==1 and settings.castColor[2]==.7 and settings.castColor[3]==0,'resource cast fill uses Blizzard gold-yellow')
check(not m.cast.endMarker:IsShown(),'fixed white endpoint removed')
R.ApplySettings();R.ApplySettings()
for _,meter in pairs(R.meters)do for _,seg in ipairs(meter.segments)do
 check(seg.bar.resourceNativeTexture.texture==nil,'repeated layout/value updates cannot restore solid native rectangles beneath rounded pills')
end end
check(h.text.text=='4.3k'and m.text.text=='3.5k','default abbreviated-only resource readouts: '..tostring(h.text.text)..' / '..tostring(m.text.text))
local posX,posY,scale=settings.parallelX,settings.parallelY,settings.parallelScale
R.Set('health.abbreviatedOnly',false)
check(h.text.text=='4.3k\n72%'and m.text.text=='3.5k','independent abbreviated toggles retain alternative format when disabled')
R.Set('health.abbreviatedOnly',true)
check(R.Get('readoutFormat')==2,'legacy readout remains value only by default')
R.Set('readoutFormat',3)
check(h.text.text=='72%'and m.text.text=='58%','shared percentage-only readout on health and power')
R.Set('readoutFormat',5)
check(h.text.text=='4.3k\n72%'and m.text.text=='3.5k\n58%','shared format stacks values above percentages')
R.Set('readoutFormat',nil)
check(h.text.text=='4.3k'and m.text.text=='3.5k','clearing shared readout restores saved formatting')
local savedMode=settings.health.textMode
R.Set('health.textMode',1)
check(h.text.text==''and m.text.text=='3.5k','legacy hidden mode stays hidden')
R.Set('health.textMode',savedMode)
check(settings.parallelX==posX and settings.parallelY==posY and settings.parallelScale==scale,'readout options preserve resource position and scale')
check(R.events.events.UNIT_MANA and not R.events.events.UNIT_POWER_UPDATE,'legacy resource events')
near(h.root:GetAlpha(),.5,'OOC health alpha')
near(m.root:GetAlpha(),.5,'OOC mana alpha')
-- Fractional fill and original source density/normal-offset geometry.
near(h.segments[15].bar.resourceValue,72)
check(h.segments[15].bar.resourceTexture:IsShown())
check(not h.segments[16].bar.resourceTexture:IsShown())
settings.parallelOpposite=false;settings.layoutStyle=1;settings.parallelDistance=36;settings.parallelCurvature=1.4;R.ApplySettings()
check(settings.parallelOpposite==nil and settings.layoutStyle==nil,'legacy flags cannot restore removed layouts')
check(R.Set('layoutStyle',1)==false and R.Set('health.curvature',2)==false,'removed layout APIs reject obsolete fields')
for i=1,20 do
 local a,b=h.segments[i].bar.points,m.segments[i].bar.points
 local dx,dy=b[4]-a[4],b[5]-a[5]
 check(math.abs(dy)<1e-9,'opposite pill centers stay at exactly the same Y')
 check(math.abs(dx)>=36-1e-9,'linked curves retain selected side and fixed lateral spacing')
end
do
 local span=19*h.geometry.spacing
 local function count(value,wanted)
  R.Set('segmentCount',value)
  check(settings.segmentCount==wanted,'resource count clamps to the supported interval')
  near((math.max(wanted,10)-1)*h.geometry.spacing,span,'segment centers retain the same total span')
 end
 count(1,10);count(100,32)
 check(#h.segments==32 and#m.segments==32,'segment density configurable and bounded')
 for i=1,32 do
  check(h.segments[i].back:IsShown()and m.segments[i].back:IsShown(),'both dense meter backdrops fill the full span')
 end
 local allocated=#frames
 count(20,20);count(32,32)
 check(#frames==allocated,'segment frames pooled')
 R.Set('segmentCount',20)

 local savedHp,oldLib,oldGuid=hp,LibStub,UnitGUID
 local amount=0
 local lib={ALL_HEALS=15,GetHealAmount=function()return amount end,GetHealModifier=function()return 1 end}
 LibStub={GetLibrary=function(_,name)if name=='LibHealComm-4.0' then return lib end end}
 UnitGUID=function()return 'player-guid'end
 hp=maxhp*.50;amount=maxhp*.10
 R.Set('segmentCount',0)
 local ribbon=h.ribbons and h.ribbons.prediction
 check(h.continuous and m.continuous and ribbon and ribbon.gate:IsShown(),'continuous health/power and live healing forecast')
 check(h.ribbons.back.textures[1]:GetTexture():match('MeterLine%.tga$'),'continuous backdrop uses the crisp meter mask')
 check(not h.segments[1].bar:IsShown() and not h.segments[1].back:IsShown(),'continuous mode hides the segmented artwork')
 near(h.ribbons.fill.gate:GetValue(),.5,'continuous fill is seeded from actual health')
 amount=0;R.UpdateHealPrediction()
 check(not ribbon.gate:IsShown(),'heal ending before an HP update clears unlanded forecast')
 hp=maxhp*.60;R.HandleEvent('UNIT_HEALTH','player');R.UpdateHealPrediction()
 check(ribbon.gate:IsShown() and h.predictionVisible,'landed heal stays visible until the animated fill catches up')
 now=now+.09;R.Tick(.04)
 check(ribbon.gate:IsShown(),'forecast handoff is still visible while fill moves')
 now=now+.25;R.Tick(.04)
 check(not ribbon.gate:IsShown() and not h.predictionVisible,'settled fill releases the prediction ribbon')
 near(h.ribbons.fill.gate:GetValue(),.6,'continuous animation finishes at actual health')

 R.Set('health.lowAlert',true);R.Set('health.lowFlash',true)
 hp=maxhp*.20;R.HandleEvent('UNIT_HEALTH','player');now=now+.29;R.Tick(.04)
 local alpha=h.continuousLayer:GetAlpha()
 check(alpha<.5,'continuous health responds to the low-resource flash')
 R.Set('segmentCount',20)
 near(h.segments[1].bar:GetAlpha(),alpha,'segmented mode inherits the active flash when swapped')
 now=now+2;R.Tick(.04)
 near(h.segments[1].back:GetAlpha(),1,'segmented backdrop settles after flash')
 R.Set('segmentCount',0)
 near(h.continuousLayer:GetAlpha(),1,'continuous mode clears its previously interrupted flash on return')
 R.Set('segmentCount',20)
 hp=savedHp;LibStub=oldLib;UnitGUID=oldGuid;R.HandleEvent('UNIT_HEALTH','player')
end
-- Low HP overrides shield/OOC fading; full mana hides outside combat.
hp=1500;mana=6000;buffs={{id=17,duration=30,expires=now+30}}
R.HandleEvent('UNIT_AURA','player');R.HandleEvent('UNIT_MANA','player')
near(h.root:GetAlpha(),1,'at25 percent full alpha')
now=now+.4;R.Tick(.04)
near(m.visual:GetAlpha(),0,'full mana hidden OOC')
hp=6000;mana=3000;combat=true;R.HandleEvent('UNIT_HEALTH','player')
near(h.root:GetAlpha(),.5,'shield dim in combat')
buffs={};R.HandleEvent('UNIT_AURA','player');near(h.root:GetAlpha(),1,'unshielded full combat alpha')
-- Mana fallback event filtering cannot be triggered by another unit.
local before=m.segments[1].bar.resourceValue
mana=1200;R.HandleEvent('UNIT_MANA','party1');near(m.segments[1].bar.resourceValue,before)
R.HandleEvent('UNIT_MANA','player');near(m.segments[1].bar.resourceValue,20)
-- Live aura ribbons and the numeric UV clip path.
combat=false;buffs={{id=139,duration=15,expires=now+15},{id=15271,duration=15,expires=now+15}}
R.HandleEvent('UNIT_AURA','player');R.Tick(.04)
check(h.timers.renew.live.gate:IsShown(),'renew live ribbon')
local initial=h.timers.renew.live.gate:GetValue();now=now+5;R.Tick(.04)
check(h.timers.renew.live.gate:GetValue()<initial,'aura timer depletes')
local visible=0
for _,t in ipairs(h.timers.renew.live.textures)do if t:IsShown()then visible=visible+1;check(#t.coords==8,'quad has legacy UV mapping')end end
check(visible>0 and visible<96,'timer clipped to partial ribbon')
-- Native casting/channel times become numeric duration gates, success reset and
-- interruption keep the recovered source's white/red result behavior.
cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
now=now+.5;R.Tick(.04)
check(m.cast.active,'cast active')
near(m.cast.gate:GetValue(),.25,'native335 cast elapsed progress')
local glowPool=R.CastFX.pools[m]
check(glowPool and glowPool.head:IsShown()and glowPool.tail[1]:IsShown(),'comet tip and curved yellow trail visible')
check(glowPool.head.blend=='ADD'and glowPool.tail[1].color[1]==1,'native additive golden glow')
local tailCount=#frames
cast=nil -- genuine terminal event: native casting API has stopped
R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal')
near(m.cast.textures[1].color[1],1)
near(m.cast.textures[1].color[2],.12,'red interruption')
R.Tick(.04);check(R.CastFX.result.interrupted and not glowPool.head:IsShown(),'interruption replaces comet with red flare')
near(m.cast.gate:GetValue(),.25,'interruption freezes actual progress instead of filling whole bar')
cast=nil;now=now+.6;R.Tick(.04)
check(not R.CastFX.result and not glowPool.host:IsShown(),'interruption fades and stops')
channel={now,now+2};R.HandleEvent('UNIT_SPELLCAST_CHANNEL_START','player','Channel')
R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Channel')
check(m.cast.active,'channel success-at-start must not prematurely flash')
now=now+1.92;R.Tick(.04)
check(not R.CastFX.result,'no success flash100ms before actual completion')
now=now+.09;channel=nil;R.Tick(.04)
check(R.CastFX.result and not R.CastFX.result.interrupted,'gold completion bloom at real channel endpoint')
check(not glowPool.burst[1]:IsShown()and glowPool.head:IsShown()and m.cast.textures[96].color[1]==1,'continuous gold-white completion and endpoint bloom without dotted glow row')
now=now+.25;R.Tick(.04);check(m.cast.textures[96].color[4]<1,'success fades smoothly')
now=now+.5;R.Tick(.04);check(not R.CastFX.result,'success finishes without residual flash')
check(#frames==tailCount,'effects reuse fixed pools across casts and channels')
cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
now=now+.4;R.Tick(.04);cast=nil;R.HandleEvent('UNIT_SPELLCAST_STOP','player','Heal')
check(R.CastFX.result and R.CastFX.result.interrupted,'early stop has interruption effect')
now=now+.6;R.Tick(.04)
cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal')
now=now+.2;R.Tick(.04);cast=nil;R.HandleEvent('UNIT_SPELLCAST_FAILED','player','Heal')
check(R.CastFX.result and R.CastFX.result.interrupted,'failed active cast has interruption effect')
cast={now,now+2};R.HandleEvent('UNIT_SPELLCAST_START','player','Heal');R.Tick(.04)
check(not R.CastFX.result and glowPool.head:IsShown(),'new cast immediately cancels stale result flare')
R.Set('castSpark',false);R.Tick(.04);check(not glowPool.host:IsShown(),'spark switch hides whole comet including trail')
R.Set('castSpark',true);R.Set('castResultFlash',false)
cast=nil;cast=nil -- genuine terminal event: native casting API has stopped
R.HandleEvent('UNIT_SPELLCAST_INTERRUPTED','player','Heal');R.Tick(.04)
check(not R.CastFX.result,'cast result switch disables both new result effects')
R.Set('castResultFlash',true)
-- Cast mana spending starts a five-second rule line on the legacy event schema.
R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Renew')
R.Tick(.04);check(m.timers.fsr.live.gate:IsShown(),'FSR after mana-cost spell')
near(m.timers.fsr.live.gate:GetValue(),5)
local expiry=R.LaneAPI.FiveSecondExpiry()
now=now+.1;R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Claw')
now=now+.1;R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Pummel')
near(R.LaneAPI.FiveSecondExpiry(),expiry,'energy and rage abilities do not restart the mana timer')
R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','UnknownCostSpell')
mana=mana-30;R.HandleEvent('UNIT_MANA','player')
near(m.timers.fsr.live.gate:GetValue(),5,'actual mana expenditure fallback starts FSR')
-- Geometry edits defer in combat; module disable hides independent cast layer.
combat=true;local old=settings.parallelX;R.Set('parallelX',77)
check(settings.parallelX==77 and R.ApplySettings()==false,'combat apply deferred')
combat=false;R.ApplySettings();near(h.root.points[4],77/settings.parallelScale)
R.Set('statusTextInherit',false);check(settings.health.textInherit==false)
R.Preview(true);check(h.segments[1].bar.resourceValue==72)
R.Preview(false);R.ResetPositions();near(settings.parallelX,0)
R.Set('enabled',false)
check(not h.root:IsShown()and not m.castLayer:IsShown(),'disable hides resource and cast roots')
check(not R.events.events.UNIT_MANA,'disable unregisters resource events')
local count=#frames
EpochModsStormscion.Resources=nil
dofile(modulePath);EpochModsStormscion.Resources.HandleEvent('PLAYER_LOGIN')
check(#frames==count+2,'disabled startup creates only lifecycle frames')
check(not next(EpochModsStormscion.Resources.meters),'disabled startup allocates no meters')
check(_G.UnitHealthPercent==nil and _G.UnitCastingDuration==nil,'no global modern API shims')
print('CPA ResourceHUD: strict335 API, source geometry/readouts, pooled density, opacity matrix, aura ribbons, native cast/channel completion, FSR, combat defer and disabled startup passed')
