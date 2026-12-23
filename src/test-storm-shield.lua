-- Native 3.3.5 mocks, with the independently built shield runtime.
local resourcePath,hostPath,enginePath=arg[1],arg[2],arg[3]or'storm-shield-engine.lua'
local function read(path)
 local stream=assert(io.open(path))
 local result=stream:read('*a');stream:close()
 return result
end
local fixture=read('test-cpa-shield.lua')
fixture=fixture:sub(assert(fixture:find('local body=[=[',1,true))+#'local body=[=[')
fixture=fixture:sub(1,assert(fixture:find('local S=R.Shield;S.Apply()',1,true))-1)
local prefix=read('test-cpa-resource.lua')
prefix=prefix:sub(1,assert(prefix:find('dofile(modulePath)',1,true))-1)
arg={resourcePath or'cpa-resource.lua',hostPath,'--owned'}
local tests=[=[
assert(loadfile(OWNED_ENGINE))()
local S=R.Shield;S.Apply()
assert(S.IsActive()and S.status=='Storm UI Shield',S.error)
local ns=S.engine;local visual=ns.TestState();local driver=ns.ownerFrames[1]
local cfg=settings.shield
advance(.5)
assert(ns.GetAbsorb()==1000 and #visual.segments==20)
near(visual.segments[20].epochFraction,1,'full shield')
do
 local E=EpochModsStormscion
 local original=UnitAura
 local buffID=81724
 local untilTime=now+5
 UnitAura=function(unit,index,filter)
  if index==2 and filter=='HELPFUL'and untilTime then
   return tostring(buffID),nil,'icon',1,nil,5,untilTime,'player',nil,nil,buffID
  end
  return original(unit,index,filter)
 end
 local rule=setTint('shieldReadout',4,buffID,1,{.2,.6,.8})
 E.ConditionalColors.ApplySettings();advance(.24)
 near(visual.segments[1].color[3],.8,'shield segments follow the rule with the readout option off')
 near(visual.text.color[3],cfg.meterColor[3],'separate shield readout defaults to its untinted color')
 R.Set('statusTextInherit',false,true);R.Set('shield.textColor',{.8,.7,.4,.65})
 near(visual.text.color[3],.4,'separate shield custom color with a tint present')
 R.Set('statusTextAuraTint',true)
 near(visual.text.color[3],.8,'separate shield readout follows its rule when enabled')
 near(visual.text.color[4],.65,'separate shield keeps custom text opacity')
 R.Preview(true);near(visual.text.color[3],.8,'shield in-world preview matches its live tint')
 R.Preview(false)
 R.Set('shield.displayMode',2);advance(.3)
 assert(R.meters.health.text.text:find('|cff3399cc',1,true),'merged shield value carries its own aura tint')
 local function previewMeter(key)
  local model=R.TimerLanes.GetLayout(true)
  for _,side in ipairs({'left','right'})do
   for _,item in ipairs(model[side].items)do if item.key==key then return item end end
  end
 end
 local sample=assert(previewMeter('health'))
 near(sample.shieldColor[3],.8,'merged preview shield art follows the actual aura tint')
 assert(sample.statusText:find('|cff3399cc',1,true),'merged preview uses the same inline RGB')
 R.Set('statusTextAuraTint',false)
 assert(R.meters.health.text.text:find('|cffccb366',1,true),'merged shield restores its custom readout with the effect active')
 assert(previewMeter('health').statusText:find('|cffccb366',1,true),'merged preview restores its custom readout')
 R.Set('shield.displayMode',1)
 near(previewMeter('shield').previewTextColor[3],.4,'separate layout sample uses the normal custom readout color')
 R.Set('statusTextAuraTint',true)
 local separate=previewMeter('shield')
 near(separate.previewTextColor[3],.8,'separate layout sample uses the shield aura color')
 near(separate.color[3],.8,'separate layout sample bar has the same color')
 untilTime=now-.01;R.HandleEvent('UNIT_AURA','player');advance(.24)
 near(visual.text.color[3],.4,'expired shield tint restores the configured color')
 near(previewMeter('shield').previewTextColor[3],.4,'expired shield tint restores the preview color')
 UnitAura=original;rule.enabled=false
 R.Set('statusTextAuraTint',false,true);R.Set('statusTextInherit',true)
end
assert(visual.shieldGate:IsShown()and visual.soulGate:IsShown(),
 'configured duration bars: '..tostring(ns.externalTimers)..' '..tostring(cfg.shieldDurationVisual)..' '..tostring(cfg.weakenedSoulVisual))
assert(visual.segments[1]:GetTexture():find([[Media\Shield]],1,true))
assert(visual.root:GetScale()==R.meters.health.root:GetScale())
effect[3]=975;ns.OnChanged();advance(.25)
near(visual.segments[20].epochFraction,.5,'partial shield segment')
assert(visual.segments[20]:GetWidth()<visual.segments[19]:GetWidth())
assert(visual.segments[20]:GetHeight()==visual.segments[19]:GetHeight())
local other={nil,nil,300,400}
lib.Core.activeEffects.bySpell['GUID-player'][11426]=other
assert(ns.GetAbsorb()==1275 and ns.GetPowerWordShieldAbsorb()==975,'merged shell excludes other shields')
ns.OnChanged();advance(.3)
R.Set('shield.displayMode',2)
assert(R.MergedShield.enabled and not visual.root:IsShown()and S.IsActive())
R.Set('shield.displayMode',1)
assert(not R.MergedShield.enabled and visual.root:IsShown())
lib.Core.activeEffects.bySpell['GUID-player'][11426]=nil
ns.OnChanged()

R.Preview(true);advance(.3)
assert(ns.PreviewUntil and ns.GetAbsorb()==635)
R.Preview(false);advance(.3)
assert(not ns.PreviewUntil and ns.GetAbsorb()==975)
R.Set('segmentCount',0);advance(.3)
assert(S.continuous.ribbons.shield.gate:IsShown()and not visual.bars[1]:IsShown())
near(S.continuous.ribbons.shield.gate:GetValue(),.975,'continuous shield fill')
do
 local function verify(stroke,meter)
  local first,last=ribbonEndSlopes(stroke)
  local g=meter.geometry
  local slope=16*g.curvature*g.mirror*math.pi/(19*g.spacing)
  assert(math.abs(first-slope)<.005 and math.abs(last+slope)<.005,'shield follows the curve through both caps')
  local cap=stroke.textures[stroke.gate.resourceReverse and #stroke.textures or 1]
  assert(cap:IsShown(),'the shield wedge starts at the selected cap')
 end
 verify(S.continuous.ribbons.shield,S.continuous)
 R.Set('parallelHorizontal',true)
 R.Preview(true);advance(.3)
 verify(S.continuous.ribbons.shield,S.continuous)
 R.Set('health.reverse',true)
 R.Set('shield.displayMode',2);advance(.3)
 local health=R.meters.health
 for _,key in ipairs({'shieldLeft','shieldRight'})do
  local rim=health.ribbons[key]
  verify(rim,health)
  local tip=rim.textures[#rim.textures]
  near(tip.resourceDrawRight,health.ribbons.back.bounds.right,'reversed shield shell and health share the endpoint')
 end
 R.Preview(false)
 R.Set('shield.displayMode',1)
 R.Set('health.reverse',false)
 R.Set('parallelHorizontal',false)
end
R.Set('segmentCount',20)
R.Set('parallelHorizontal',true)
local m=R.meters.health
near(visual.bars[20].points[4],19*m.geometry.spacing/2,'horizontal endpoint')
R.Set('parallelHorizontal',false)
near(visual.bars[20].points[5],19*m.geometry.spacing/2,'vertical endpoint')

-- Reload can restore an observed amount only for the same aura.
lib.Enabled=false
cfg.epochTracking={guid='GUID-player',id=17,expires=expires,remaining=750,capacity=1000}
ns.ResetTracking();ns.OnChanged()
assert(ns.GetAbsorb()==750 and ns.capacity==1000)
ns.CombatLog(now,'SWING_DAMAGE','enemy','Enemy',0,'GUID-player','Player',0,10,0,1,0,0,25)
assert(ns.GetAbsorb()==725 and cfg.epochTracking.remaining==725)
ns.CombatLog(now,'SPELL_MISSED','enemy','Enemy',0,'GUID-player','Player',0,1,'Hit',4,'ABSORB',false,125)
assert(ns.GetAbsorb()==600,'client miss suffix gives the absorbed amount')
ns.CombatLog(now,'SPELL_DAMAGE','enemy','Enemy',0,'someone-else','Other',0,1,'Hit',4,10,0,4,0,0,100)
assert(ns.GetAbsorb()==600,'unrelated destinations cannot spend shields')
ns.CombatLog(now,'ENVIRONMENTAL_DAMAGE','world','World',0,'GUID-player','Player',0,'FALLING',10,0,1,0,0,50)
assert(ns.GetAbsorb()==550,'environmental absorption spends the known shield')

local originalAura=UnitAura
UnitAura=function(unit,i,filter)
 if i==2 and filter=='HELPFUL'then return 'Ice Barrier',nil,1,1,nil,30,expires,'player',false,false,11426 end
 return originalAura(unit,i,filter)
end
ns.OnChanged()
assert(ns.GetAbsorb()==nil and visual.text.text=='?' and not cfg.epochTracking,'overlapping shields invalidate unknown attribution')
UnitAura=originalAura
ns.OnChanged();assert(ns.GetAbsorb()==nil,'an invalidated estimate cannot return when competing auras leave')

GetSpellDescription=function(id)if id==17 then return 'Shields the target, absorbing up to 1,200 damage.'end end
expires=now+30
ns.CombatLog(now,'SPELL_AURA_REFRESH','GUID-player','Player',0,'GUID-player','Player',0,17,'Shield',2)
advance(.3)
assert(ns.GetAbsorb()==1200 and cfg.epochTracking.capacity==1200,'a new own cast uses the rank description')
UnitGetTotalAbsorbs=function()return 800 end
ns.OnChanged()
assert(ns.GetAbsorb()==800 and ns.capacity==1200,'native amount overrides a combat-log estimate')
UnitGetTotalAbsorbs=nil
advance(.2)
ns.CombatLog(now,'SPELL_AURA_REFRESH','GUID-player','Player',0,'GUID-player','Player',0,17,'Shield',2)
assert(ns.GetAbsorb()==nil,'refresh before the aura update cannot apply a new amount to the old aura')
expires=now+30
driver.scripts.OnEvent(driver,'UNIT_AURA','player')
assert(ns.GetAbsorb()==1200,'delayed aura update completes the verified refresh')

cfg.shieldDurationVisual=false;cfg.weakenedSoulVisual=false
R.ApplySettings();advance(.25)
assert(not driver.scripts.OnUpdate,'no steady updater for hidden duration bars')
advance(expires-now+.01);advance(.3)
assert(ns.GetAbsorb()==0 and not visual.state.active and not visual.text:IsShown(),'native deadline clears an expired shield')
assert(not driver.scripts.OnUpdate,'expiry stops the update handler')
R.Set('shield.enabled',false)
assert(ns.suspended and not next(driver.events)and not driver.scripts.OnEvent and not driver.scripts.OnUpdate)
R.Set('shield.enabled',true)
assert(S.IsActive()and driver.events.UNIT_AURA)
do
 local L=R.TimerLanes
 local c=L.GetSettings()
 assert(L.TimerSuggested(12,'DRUID')and L.TimerSuggested(13,'DRUID')and not L.TimerSuggested(4,'DRUID'))
 assert(L.TimerSuggested(11,'ROGUE')and not L.TimerSuggested(3,'ROGUE')and L.TimerSuggested(9,'WARRIOR'))
 assert(L.TimerSuggested(6,'PRIEST')and not L.TimerSuggested(6,'WARLOCK'))
 for _,key in ipairs(L.keys)do c[key..'Source']=1 end
 c.enabled=true;c.priorityBuffsV1=true;c.timerDisplayMode='off';c.iconDisplayMode='off'
 settings.health.enabled=false;settings.mana.enabled=false;settings.shield.enabled=false
 settings.health.textEnabled=false;settings.mana.textEnabled=false
 local E=EpochModsStormscion
 E.CPA.Font=function(text,size,flags)text:SetFont('Fonts\\FRIZQT__.TTF',size,flags)end
 local subscribed={}
 E.PlayerTimers={SetResourceTickers=function(e,m)subscribed={e,m}end,GetEnergyTicker=function()return .4,.9,1,20,.8 end}
 R.ApplySettings()
 local ok,k=L.AddReadout('left',12);assert(ok,k)
 local cell=L.readoutSlots[k].cell
 assert(cell:IsShown()and subscribed[1]and not subscribed[2]and cell.tickerFace,'independent energy without a meter, values or a timer bar')
 local fill=cell.tickerFace.fill
 local style='lanes.'..k..'TickerStyle'
 assert(R.Get(style)==1 and fill and fill:IsShown()and not cell.durationRing)
 assert(math.abs(fill.height/fill.width-.4)<.001 and math.abs(fill.coords[3]-.6)<.001 and fill.coords[4]==1)
 assert(fill.points[1]=='BOTTOM'and fill.points[3]=='CENTER'and fill.points[5]==-fill.width/2)
 assert(R.Set(style,2))
 assert(not fill:IsShown()and cell.durationRing.fill.phase and cell.tickerFace.text.text=='+20')
 assert(R.Set(style,1))
 assert(fill:IsShown()and not cell.durationRing.fill.phase and cell.tickerFace.fill==fill)
 assert(R.Set('lanes.'..k..'Size',40))
 assert(fill.width==38 and math.abs(fill.height-15.2)<.001,'resize recomputes the existing crop at the same phase')
 assert(R.Set('lanes.'..k..'Size',22))
 assert(R.Set('lanes.'..k..'IconRing',false))
 assert(not fill:IsShown()and not cell.durationRing.fill.phase,'the progress switch still hides either style')
 assert(R.Set('lanes.'..k..'IconRing',true))
 assert(fill:IsShown())
 L.PaintTickerFill(cell,22,0,1,.9,.1,1,nil,0)
 assert(not fill:IsShown()and not cell.tickerFace.text:IsShown())
 L.PaintTickerFill(cell,22,1,1,.9,.1,1,20,1,'custom')
 assert(fill:GetHeight()==fill:GetWidth()and fill.coords[3]==0 and cell.portraitShown)
 L.PaintBottomReadout(cell,c,k,22,'spell',{1,1,1},false,.5,4)
 assert(not fill:IsShown()and cell.durationRing.fill.phase==.5 and cell.readoutText.text=='4')
 L.PaintBottomReadout(cell,c,k,22,'spell',{1,1,1},true,.4,0,20,1,1)
 assert(fill:IsShown()and not cell.readoutText:IsShown()and not cell.portraitShown)
 assert(L.AddTimer(k,13));assert(subscribed[2])
 local added,second=L.AddReadout('left',8);assert(added,second)
 assert(L.AddSpell(second,17))
 local orig=UnitAura
 UnitAura=function(unit,i,filter)
  if i==1 and filter=='HELPFUL'then return 'Power Word: Shield',nil,'shield',1,nil,15,now+15,'player',false,false,17 end
 end
 L.RefreshAuras()
 assert(L.readoutSlots[second].cell:IsShown(),'a custom aura reuses the player scan')
 assert(L.ChangeReadout(second,-1))
 assert(c.readouts[1].key==second)
 assert(L.ChangeReadout(second,'toggle'))
 assert(not L.readoutSlots[second]and not L.readoutAuras)
 assert(L.ChangeReadout(second,'remove'))
 assert(L.SetSegmentEnabled('health',true,'left'))
 assert(L.SetReadoutAnchor(k,'health'))
 assert(L.GetLayout(true).left.readouts[1].anchor=='health')
 assert(L.RemoveSegment('health'))
 assert(not c.readouts[1].anchor and c.readouts[1].offset and L.readoutSlots[k].cell==cell)
 assert(L.ChangeReadout(k,'transfer'))
 assert(#L.GetLayout(true).right.readouts==1)
 settings.parallelHorizontal=true;R.ApplySettings()
 assert(L.readoutSlots[k].cell:IsShown())
 assert(L.ChangeReadout(k,'remove'))
 assert(c[k..'TickerStyle']==nil,'a reused readout key starts with the default fill')
 assert(not cell:IsShown()and not subscribed[1]and not subscribed[2]and L.readoutCount==0)
 UnitAura=orig
end
do
 local L=R.TimerLanes
 local c=L.GetSettings()
 local h=R.meters.health
 c.timerDisplayMode='all';c.compact=true
 settings.parallelHorizontal=false;settings.parallelSwapped=false
 settings.parallelScale=.75;settings.parallelCurvature=0
 settings.health.enabled=true;settings.health.previewRemoved=nil
 settings.health.textEnabled=false;settings.mana.textEnabled=false
 settings.healPrediction=false
 local original=UnitAura
 local active={}
 UnitAura=function(_,i,filter)
  if filter~='HELPFUL'then return end
  local aura=active[i]
  if aura then return tostring(aura.id),nil,'active-icon-'..aura.id,1,nil,30,aura.expires,'player',false,false,aura.id end
 end
 assert(R.ApplySettings())
 local a,nearKey=L.AddLane('left','health',8,{{type='spell',id=101}})
 local b,farKey=L.AddLane('left','health',8,{{type='spell',id=102}})
 assert(a,nearKey);assert(b,farKey)
 local nearLane,farLane=L.slots[nearKey],L.slots[farKey]
 if math.abs(nearLane.baseOffset)>math.abs(farLane.baseOffset)then
  nearKey,farKey=farKey,nearKey;nearLane,farLane=farLane,nearLane
 end
 local farID=c[farKey..'Items'][1].id
 local nearID=c[nearKey..'Items'][1].id
 local added,k=L.AddReadout('left',8);assert(added,k)
 assert(L.AddSpell(k,103));assert(L.SetReadoutAnchor(k,farKey))
 local s=L.readoutSlots[k]
 local function refresh()R.HandleEvent('UNIT_AURA','player')end
 local function aura(id)return{id=id,expires=now+30}end
 local function snapped(v)
  local scale=h.root:GetEffectiveScale()
  return math.floor(v*scale+.5)/scale
 end
 local base=farLane.baseOffset
 active={aura(farID),aura(103)}
 refresh()
 assert(s.cell:IsShown()and farLane.compactActive and farLane.offset~=base,'fixture compacts an active lane into an empty position')
 local compact=farLane.offset
 near(s.cell.points[4],snapped(h.geometry.offset+L.ContentOffset(farLane,farLane.activeWidth)),'readout follows live vertical compaction')
 assert(s.cell.portraitPath=='active-icon-103','readout uses the observed aura art')
 local writes=0
 s.cell.SetPoint=function(self,...)writes=writes+1;frame.SetPoint(self,...)end
 advance(.1);advance(.1)
 assert(writes==0,'steady geometry does not rewrite readout anchors')
 local aligned=s.cell.points[4]
 active={aura(103)}
 refresh()
 assert(farLane.offset==base and not farLane.compactActive and s.cell:IsShown())
 near(s.cell.points[4],aligned,'a temporarily inactive lane keeps the last active slot')
 assert(R.ApplySettings())
 near(s.cell.points[4],aligned,'a settings refresh preserves the dormant slot')

 active={aura(nearID),aura(103)}
 refresh()
 active={aura(nearID),aura(farID),aura(103)}
 refresh()
 assert(farLane.offset~=compact,'the first lane owns the nearer position')
 local ok,second=L.AddReadout('left',8);assert(ok,second)
 assert(L.AddSpell(second,103));assert(L.SetReadoutAnchor(second,farKey))
 local t=L.readoutSlots[second]
 local gap=math.abs(s.cell.points[4]-t.cell.points[4])
 assert(gap>=(s.size+t.size)/2+math.max(s.gap,t.gap),'cells attached to the same bar respect the scaled gap')
 near(s.cell.points[4],snapped(h.geometry.offset+farLane.offset),'the first attachment keeps its target')
 local off=s.xOffset
 assert(L.SetReadoutAnchor(k,nil))
 near(s.xOffset,off,'manual detachment keeps the aligned position')
 assert(L.SetReadoutAnchor(k,farKey))
 assert(L.ChangeReadout(second,'remove'))

 assert(R.Set('parallelSwapped',true))
 assert(s.side=='right'and s.cell.points[2]==h.root,'attachments move with their bank on side swap')
 assert(R.Set('parallelHorizontal',true))
 local function lowerEdge()
  local edge=settings.health.width/2
  for _,lane in ipairs({nearLane,farLane})do
   if lane.compactActive then edge=math.max(edge,L.ContentOffset(lane,lane.activeWidth)+lane.activeWidth/2)end
  end
  return edge
 end
 local function horizontalY()
  return snapped(-h.geometry.offset-lowerEdge()-s.gap-s.size/2)
 end
 near(s.cell.points[4],0,'horizontal readout centers across the bar length')
 near(s.cell.points[5],horizontalY(),'horizontal row is below the live stack')
 local oldY=s.cell.points[5]
 active={aura(103)}
 refresh()
 active={aura(farID),aura(103)}
 refresh()
 assert(oldY~=horizontalY(),'fixture changes the live horizontal stack height')
 near(s.cell.points[5],horizontalY(),'horizontal row follows compaction without applying settings')
 assert(R.Set('parallelHorizontal',false))
 assert(R.Set('parallelScale',1.25))
 off=s.xOffset
 assert(L.ChangeReadout(k,'toggle'))
 assert(L.RemoveLane(farKey))
 local definition=c.readouts[1]
 assert(not definition.anchor and definition.side=='right','deleting a bar detaches a disabled readout on the current side')
 near(definition.offset,off,'deletion remembers the last aligned position of a disabled readout')
 assert(L.ChangeReadout(k,'toggle'))
 assert(s.cell:IsShown())
 near(s.xOffset,off,'re-enabling restores the detached position')
 c.readouts[1]={key=k,side=definition.side,offset=definition.offset}
 assert(R.ApplySettings())
 near(s.xOffset,off,'the saved detached position survives rebuilding the readout')
 assert(L.ChangeReadout(k,'remove'))
 assert(L.RemoveLane(nearKey))
 settings.shield.enabled=true;settings.shield.attach=2;settings.shield.displayMode=1
 assert(R.ApplySettings())
 local added,shieldKey=L.AddReadout('left',8);assert(added,shieldKey)
 assert(L.AddSpell(shieldKey,103));assert(L.SetReadoutAnchor(shieldKey,'shield'))
 local shieldCell=L.readoutSlots[shieldKey].cell
 assert(shieldCell.points[2]==R.meters.mana.root)
 near(shieldCell.points[4],snapped(L.GetLayout().shieldPlacement.position),'readout follows the separate shield center')
 assert(R.Set('shield.displayMode',2))
 assert(shieldCell.points[2]==h.root and L.readoutSlots[shieldKey].side=='right','a merged shield follows health with Mana still saved as its separate attachment')
 near(shieldCell.points[4],snapped(h.geometry.offset),'merged shield and health share a center')
 assert(L.ChangeReadout(shieldKey,'remove'))
 assert(R.Set('shield.enabled',false))
 UnitAura=original
end
do
 local E,L=EpochModsStormscion,R.TimerLanes
 local c=L.GetSettings()
 local original=UnitAura
 c.timerDisplayMode='off';settings.health.enabled=false
 settings.mana.enabled=false;settings.shield.enabled=false
 local function ticking()
  for _,f in ipairs(frames)do if f.resourceTickInstalled then return true end end
  return false
 end
 local auraExpiry
 UnitAura=function(_,i,filter)
  if i==1 and filter=='HELPFUL'and auraExpiry then return 'Tracked aura',nil,'aura-icon',1,nil,4,auraExpiry,'player',false,false,104 end
 end
 local energy,mana,energyAt,manaAt,reads
 reads=0
 E.PlayerTimers={
  SetResourceTickers=function(e,m)energy,mana=e,m end,
  GetEnergyTicker=function()
   reads=reads+1
   if energyAt and now<energyAt then return .4,1,1,20,.8 end
  end,
  ManaTickerWaiting=function(t)return mana and manaAt and t<manaAt end,
  GetManaTicker=function()
   if manaAt and now>=manaAt and now<manaAt+.2 then return .2,1,1,45,1 end
  end,
 }
 UnitAffectingCombat=function()return combat end
 local ok,auraKey=L.AddReadout('left',8);assert(ok,auraKey)
 assert(L.AddSpell(auraKey,104))
 c[auraKey..'Value']=false
 assert(R.ApplySettings())
 local auraCell=L.readoutSlots[auraKey].cell
 advance(.5)
 assert(not ticking()and not auraCell:IsShown(),'an empty aura tracker lets the Resources driver sleep')
 auraExpiry=now+.2
 R.HandleEvent('UNIT_AURA','player')
 assert(ticking()and auraCell:IsShown()and auraCell.portraitShown and not(auraCell.readoutText and auraCell.readoutText:IsShown()),
  'aura event wakes an icon with its value disabled')
 advance(.3)
 assert(not ticking()and not auraCell:IsShown(),'expiry clears the ring and retires the shared updater')
 c[auraKey..'Visibility']=2
 assert(R.ApplySettings())
 auraExpiry=now+4
 R.HandleEvent('UNIT_AURA','player');advance(.05)
 assert(not L.readoutAuras and not auraCell:IsShown()and not ticking(),'combat-only aura waits without using the readout scan')
 combat=true;R.HandleEvent('PLAYER_REGEN_DISABLED');advance(.05)
 assert(L.readoutAuras and auraCell:IsShown(),'combat wakes an aura that appeared while its readout was hidden')
 combat=false;R.HandleEvent('PLAYER_REGEN_ENABLED');advance(.05)
 assert(not L.readoutAuras and not auraCell:IsShown()and not ticking(),'leaving combat clears the readout and releases the clock')
 assert(L.ChangeReadout(auraKey,'remove'))

 local added,key=L.AddReadout('left',12);assert(added,key)
 local cell=L.readoutSlots[key].cell
 c[key..'Visibility']=3;assert(R.ApplySettings())
 advance(.1)
 assert(energy and not mana and not ticking(),'subscribed energy idles when the player clock has no phase')
 energyAt=now+.2;L.WakePowerTicker();advance(.05)
 assert(cell:IsShown()and ticking(),'the player ticker wake renders the first phase')
 combat=true;R.HandleEvent('PLAYER_REGEN_DISABLED');advance(.05)
 local samples=reads
 assert(not energy and not cell:IsShown()and not ticking())
 R.HandleEvent('UNIT_DISPLAYPOWER','player');advance(.05)
 assert(reads==samples,'the hidden energy tracker does not read the clock')
 combat=false;energyAt=now+.2;R.HandleEvent('PLAYER_REGEN_ENABLED');advance(.05)
 assert(energy and cell:IsShown(),'energy wakes when the out-of-combat readout returns')
 c[key..'Value']=false;c[key..'IconMode']=1;c[key..'IconRing']=false
 assert(R.ApplySettings());advance(.04)
 assert(not energy and not cell:IsShown()and not ticking(),'a readout with all visuals off has no ticker subscription')
 c[key..'IconMode']=2
 assert(R.ApplySettings())
 assert(energy and cell:IsShown(),'the icon alone restores the subscription')
 assert(R.Set('layoutHidden',true))
 assert(not energy and not cell:IsShown()and not ticking(),'hiding Resources unsubscribes the ticker and stops the scheduler')
 assert(R.Set('layoutHidden',false))
 assert(energy and cell:IsShown()and L.readoutSlots[key].cell==cell)
 local wasDead=UnitIsDeadOrGhost
 local dead=true
 UnitIsDeadOrGhost=function()return dead end
 R.HandleEvent('PLAYER_DEAD')
 assert(not energy and not cell:IsShown()and not ticking(),'death also releases ticker subscriptions')
 dead=false;R.HandleEvent('PLAYER_ALIVE')
 assert(energy and cell:IsShown()and L.readoutSlots[key].cell==cell)
 UnitIsDeadOrGhost=wasDead
 advance(.3)
 assert(not cell:IsShown()and not ticking(),'energy stops after the last visible phase')
 assert(L.ChangeReadout(key,'remove'))

 local addedMana,manaKey=L.AddReadout('right',13);assert(addedMana,manaKey)
 local manaCell=L.readoutSlots[manaKey].cell
 manaAt=now+.2;L.WakePowerTicker();advance(.1)
 assert(mana and ticking()and not manaCell:IsShown(),'mana keeps its deadline during the five-second lockout')
 advance(.12)
 assert(manaCell:IsShown()and ticking(),'mana starts without a new event when the lockout expires')
 advance(.3)
 assert(not manaCell:IsShown()and not ticking())
 assert(R.Set('enabled',false))
 assert(not energy and not mana and L.readoutCount==0)
 assert(R.Set('enabled',true))
 assert(L.ChangeReadout(manaKey,'remove'))

 local fsrLeft,fsrRight
 do
  local added,k=L.AddReadout('left',3);assert(added,k);fsrLeft=k
  local added,k=L.AddReadout('right',3);assert(added,k);fsrRight=k
 end
 c[fsrLeft..'Size']=48;c[fsrRight..'Size']=48
 assert(R.Set('parallelDistance',4))
 assert(not settings.parallelHorizontal)
 local left,right=L.readoutSlots[fsrLeft],L.readoutSlots[fsrRight]
 R.HandleEvent('UNIT_SPELLCAST_SUCCEEDED','player','Renew');advance(.05)
 assert(left.cell:IsShown()and right.cell:IsShown()and ticking(),'a mana-cost cast wakes independent five-second timers')
 local function separated()
  local lx,ly=left.cell.points[4],left.cell.points[5]
  local rx,ry=right.cell.points[4],right.cell.points[5]
  local lm,rm=R.meters.mana,R.meters.health
  assert(left.cell.points[2]==lm.root and right.cell.points[2]==rm.root)
  local shift=rm.readoutBankShift-lm.readoutBankShift
  if settings.parallelHorizontal then ry=ry-shift else rx=rx+shift end
  local gap=(left.size+right.size)/2+math.max(left.gap,right.gap)
  assert(math.abs(lx-rx)<gap and math.abs(ly-ry)+1e-5>=gap,'readouts in opposite banks clear each other at minimum spacing')
 end
 separated()
 assert(R.Set('parallelHorizontal',true))
 separated()
 advance(5.1)
 assert(not left.cell:IsShown()and not right.cell:IsShown()and not ticking(),'five-second expiry returns the driver to idle')
 assert(L.ChangeReadout(fsrLeft,'remove'));assert(L.ChangeReadout(fsrRight,'remove'))

 local cells={}
 for pass=1,2 do
  local frameCount=#frames
  for i=1,12 do
   local created,k=L.AddReadout('left',12);assert(created,k)
   if pass==1 then cells[k]=L.readoutSlots[k].cell
   else assert(cells[k]==L.readoutSlots[k].cell,'readout frames are reused by key')end
  end
  assert(not L.AddReadout('left',12)and L.readoutCount==12)
  for k in pairs(cells)do assert(L.ChangeReadout(k,'remove'));assert(not cells[k]:IsShown())end
  if pass==2 then assert(#frames==frameCount,'warming the bounded pool prevents new frames during reuse')end
 end
 advance(.1)
 assert(not ticking()and not energy and not mana and L.readoutCount==0)
 UnitAura=original
end
print('PASS: Storm UI shield lifecycle, native and provider readings, conservative 3.3.5 estimates, controls, crop and merge')
print('PASS: independent readout compaction, attachment, visibility, ticker lifecycle and bounded frame reuse')
]=]
OWNED_ENGINE=enginePath
assert(loadstring(prefix..fixture..tests,'Storm UI shield runtime'))()
