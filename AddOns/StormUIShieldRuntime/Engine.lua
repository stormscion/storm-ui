-- Event-driven Power Word: Shield for Storm UI. Uses original pill masks.
local E=EpochModsStormscion
local shieldIDs={[17]=true,[592]=true,[600]=true,[3747]=true,[6065]=true,[6066]=true,
 [10898]=true,[10899]=true,[10900]=true,[10901]=true,[25217]=true,[25218]=true,[48065]=true,[48066]=true}
local otherShields={11426,1463,543,6143,7812,47753,58597,64413}
local media=[[Interface\AddOns\EpochModsStormscion\Media\Shield\]]
local fontPath=[[Interface\AddOns\EpochModsStormscion\Fonts\IosevkaTerm-SemiBold.ttf]]
local styles={rounded='Rounded',chevron='Chevron',curved='Curved'}
local outlines={none='',outline='OUTLINE',thick='THICKOUTLINE'}
local subscriptions={'PLAYER_ENTERING_WORLD','UNIT_AURA','PLAYER_DEAD','PLAYER_ALIVE','COMBAT_LOG_EVENT_UNFILTERED'}
local max,min,abs,floor=math.max,math.min,math.abs,math.floor

local function bounded(value)
 if type(value)=='number'and value>=0 and value<100000000 then return value end
end

local function show(widget,wanted)
 if wanted then
  if not widget:IsShown()then widget:Show()end
 elseif widget:IsShown()then widget:Hide()end
end

local function amountInDescription(description)
 if type(description)~='string'then return end
 local value=description:lower():match('absorb%a*%s+up to%s+([%d,]+)%s+damage')
  or description:lower():match('absorb%a*%s+([%d,]+)%s+damage')
 return value and bounded(tonumber((value:gsub(',',''))))
end

local function providerEffects(guid,id)
 if not LibStub or not guid then return end
 for _,name in ipairs({'AbsorbsMonitor-1.0','SpecializedAbsorbs-1.0'})do
  local lib=LibStub:GetLibrary(name,true)
  local active=lib and lib.Enabled~=false and lib.Core and lib.Core.activeEffects
  local bySpell=active and active.bySpell
  if bySpell and type(bySpell[guid])=='table'then
   local effects=bySpell[guid]
   local effect=effects[id]
   if type(effect)=='table'and bounded(effect[3])and (bounded(effect[4])or 0)>0 then return effects end
  end
 end
end

function E.CreateShieldEngine(settings,onNamespace)
 local root=CreateFrame('Frame',nil,UIParent)
 local pills=CreateFrame('Frame',nil,root)
 pills:SetAllPoints(root)
 local frame=CreateFrame('Frame',nil,UIParent)
 root:EnableMouse(false)
 local text=root:CreateFontString(nil,'OVERLAY')
 local state={active=false,expiring=false,max=0,fraction=0}
 local bars,segments={},{}
 local ns={phase='loaded',label='Storm UI Shield',saved=settings,visualRoot=root,pillRoot=pills,ownerFrames={frame}}
 local active,soul,overlap,record,pending,nativeAura,nativeExpiry
 local layout,tween,deadline,tooltip,hasAbsorbEvent
 local lastLayout,lastFraction,lastContinuous
 local observedAt
 local elapsed=0
 local foundShieldName=GetSpellInfo and GetSpellInfo(17)
 local foundSoulName=GetSpellInfo and GetSpellInfo(6788)
 local overlapNames,overlapIDs={},{}
 for _,id in ipairs(otherShields)do
  local name=GetSpellInfo and GetSpellInfo(id)
  if name then overlapNames[name]=true end
  overlapIDs[id]=true
 end
 local shieldAura,soulAura={},{}
 local notify

 local function scan()
  if not UnitAura or UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')then return end
  local now=GetTime()
  local shield,weak,competing
  for i=1,40 do
   local name,_,_,_,_,duration,expiration,caster,_,_,id=UnitAura('player',i,'HELPFUL')
   if not name then break end
   if type(expiration)=='number'and expiration>now then
    if id and (shieldIDs[id]or name==foundShieldName)then
     if shield then competing=true
     else
      shield=shieldAura
      shield.spellId,shield.duration,shield.expirationTime,shield.caster=id,duration,expiration,caster
     end
    elseif overlapIDs[id]or overlapNames[name]then competing=true end
   end
  end
  for i=1,40 do
   local name,_,_,_,_,duration,expiration,_,_,_,id=UnitAura('player',i,'HARMFUL')
   if not name then break end
   if (id==6788 or name==foundSoulName)and type(expiration)=='number'and expiration>now then
    weak=soulAura;weak.duration,weak.expirationTime=duration,expiration
    break
   end
  end
  return shield,weak,competing
 end

 local function libraryReading()
  local effects=active and providerEffects(UnitGUID and UnitGUID('player'),active.spellId)
  local effect=effects and effects[active.spellId]
  if type(effect)~='table'then return end
  local left,capacity=bounded(effect[3]),bounded(effect[4])
  if not left or not capacity or capacity==0 then return end
  local total,totalCapacity=0,0
  for _,entry in pairs(effects)do
   if type(entry)=='table'then
    local amount=bounded(entry[3])or 0
    if amount>0 then
     total=total+amount
     totalCapacity=totalCapacity+max(amount,bounded(entry[4])or 0)
    end
   end
  end
  return left,max(capacity,left),total,max(totalCapacity,capacity)
 end

 local function heldReading(total)
  if ns.PreviewUntil and ns.PreviewUntil>GetTime()then return 635,1000 end
  if not active or active.expirationTime<=GetTime()then return 0,0 end
  local left,capacity,combined,combinedCapacity=libraryReading()
  if left then
   if total then return combined,combinedCapacity end
   return left,capacity
  end
  if overlap then return end
  if UnitGetTotalAbsorbs then
   local current=bounded(UnitGetTotalAbsorbs('player'))
   if current and (current>0 or nativeExpiry==active.expirationTime)then
    nativeAura=max(nativeExpiry==active.expirationTime and nativeAura or 0,current,record and record.capacity or 0)
    nativeExpiry=active.expirationTime
    return current,nativeAura
   end
  end
  if record then return record.remaining,record.capacity end
 end

 function ns.GetAbsorb()return(heldReading(true))end
 function ns.GetPowerWordShieldAbsorb()return(heldReading(false))end
 function ns.FindShield()return active and active.expirationTime>GetTime()and active or nil end

 function ns.ReadCapacity(id)
  local amount=GetSpellDescription and amountInDescription(GetSpellDescription(id))
  if amount then return amount end
  if not tooltip then
   tooltip=CreateFrame('GameTooltip','StormUIShieldSpellTooltip',UIParent,'GameTooltipTemplate')
  end
  if not tooltip.SetOwner or not tooltip.SetHyperlink or not tooltip.NumLines then return end
  tooltip:SetOwner(UIParent,'ANCHOR_NONE')
  local ok=pcall(tooltip.SetHyperlink,tooltip,'spell:'..id)
  if ok then
   for i=3,tooltip:NumLines()do
    local line=_G['StormUIShieldSpellTooltipTextLeft'..i]
    amount=line and amountInDescription(line:GetText())
    if amount then break end
   end
  end
  tooltip:Hide()
  return amount
 end

 local function save()
  if record then
   local cache=settings.epochTracking or {}
   cache.guid,cache.id,cache.expires=record.guid,record.id,record.expires
   cache.remaining,cache.capacity=record.remaining,record.capacity
   settings.epochTracking=cache
  else settings.epochTracking=nil end
 end

 local function sameAura(entry,guid)
  return type(entry)=='table'and entry.guid==guid and entry.id==active.spellId
   and type(entry.expires)=='number'and abs(entry.expires-active.expirationTime)<.05
 end

 function ns.ResetTracking()
  active,soul,overlap,record,pending,nativeAura,nativeExpiry=nil,nil,nil,nil,nil,nil,nil
  observedAt=nil
  ns.shieldExpires=nil
  ns.capacity=nil
 end

 function ns.Sync()
  local previous=ns.shieldExpires
  active,soul,overlap=scan()
  ns.shieldExpires=active and active.expirationTime or nil
  local now=GetTime()
  if ns.shieldExpires~=previous then observedAt=now end
  if pending and pending.untilTime<now then pending=nil end
  if not active or overlap then
   record=nil
   save()
  else
   local guid=UnitGUID and UnitGUID('player')
   if not sameAura(record,guid)then
    record=nil
    local cached=settings.epochTracking
    if guid and sameAura(cached,guid)and bounded(cached.capacity)and bounded(cached.remaining)
     and cached.capacity>0 and cached.remaining<=cached.capacity then
     record={guid=guid,id=active.spellId,expires=active.expirationTime,remaining=cached.remaining,capacity=cached.capacity}
    end
   end
   if pending and active.spellId==pending.id and active.expirationTime~=pending.before then
    local amount=pending.amount
    if amount then
     record={guid=guid,id=active.spellId,expires=active.expirationTime,remaining=amount,capacity=amount}
    end
    pending=nil
   end
   save()
  end
  local _,capacity=heldReading(false)
  ns.capacity=capacity
 end

 local function timer(color)
  local bar=CreateFrame('StatusBar',nil,root)
  bar:SetStatusBarTexture([[Interface\Buttons\WHITE8X8]])
  bar:SetStatusBarColor(unpack(color))
  bar:SetMinMaxValues(0,1)
  bar:Hide()
  return bar
 end
 local shieldGate=timer(settings.meterColor or {1,.76,0})
 local soulGate=timer(settings.weakenedSoulColor or {.75,.35,.27})
 local expiryTimer=E.ClientCompat and E.ClientCompat.NewTimer(frame)

 function ns.TestState()
  return {root=root,segments=segments,bars=bars,state=state,text=text,soulGate=soulGate,shieldGate=shieldGate}
 end

 local function color()
  return ns.ResourceColor and ns.ResourceColor()or settings.meterColor or {1,.76,0}
 end

 function ns.RefreshColors()
  local tint=color()
  for _,segment in ipairs(segments)do segment:SetVertexColor(unpack(tint))end
  shieldGate:SetStatusBarColor(unpack(tint))
  soulGate:SetStatusBarColor(unpack(settings.weakenedSoulColor or {.75,.35,.27}))
  if ns.ResourceReadoutColor then
   local readout,alpha=ns.ResourceReadoutColor()
   text:SetTextColor(readout[1],readout[2],readout[3],alpha)
  else text:SetTextColor(unpack(settings.textInherit and tint or settings.textColor or tint))end
 end

 local function pill(i)
  if bars[i]then return bars[i],segments[i]end
  local bar=CreateFrame('Frame',nil,pills)
  local texture=bar:CreateTexture(nil,'ARTWORK')
  texture:SetVertexColor(unpack(color()))
  bar.resourceTexture=texture
  bar.resourceOrientation='HORIZONTAL'
  bars[i],segments[i]=bar,texture
  return bar,texture
 end

 local function paintSegment(bar,texture,fraction)
  texture.epochFraction=fraction
  show(bar,fraction>0)
  if fraction<=0 then return end
  local api=E.Resources and E.Resources.LaneAPI
  if api and api.DrawSlice then api.DrawSlice(bar,texture,0,fraction)
  else
   texture:ClearAllPoints()
   texture:SetPoint('LEFT',bar,'LEFT',0,0)
   texture:SetSize(bar:GetWidth()*fraction,bar:GetHeight())
   texture:SetTexCoord(0,fraction,0,1)
   show(texture,true)
  end
 end

 local function drawTimer(bar,aura,visible,now)
  local remaining=aura and aura.expirationTime-now or 0
  local duration=aura and tonumber(aura.duration)or 0
  visible=visible and duration>0 and remaining>0
  show(bar,visible)
  if visible then bar:SetValue(min(1,remaining/duration))end
  return visible
 end

 local previewAura={duration=8}
 local function paint(now)
  if not layout then return false end
  if tween then
   local progress=min(1,(now-tween.start)/tween.duration)
   state.fraction=tween.from+(tween.to-tween.from)*progress
   if progress==1 then tween=nil;state.expiring=false end
  end
  if lastLayout~=layout or lastFraction~=state.fraction or lastContinuous~=ns.Continuous then
   lastLayout,lastFraction,lastContinuous=layout,state.fraction,ns.Continuous
   if ns.Continuous then ns.Continuous(state.fraction) end
   local cells=state.fraction*layout.count
   for i,bar in ipairs(bars)do
    local shown=not ns.Continuous and i<=layout.count
    paintSegment(bar,segments[i],shown and max(0,min(1,cells-i+1))or 0)
   end
  end
  local preview=ns.PreviewUntil and ns.PreviewUntil>now
  previewAura.expirationTime=preview and ns.PreviewUntil or 0
  local open=root:IsShown()and not ns.externalTimers
  local shieldRunning=drawTimer(shieldGate,preview and previewAura or active,open and settings.shieldDurationVisual,now)
  local soulRunning=drawTimer(soulGate,preview and previewAura or soul,open and settings.weakenedSoulVisual,now)
  return tween~=nil or shieldRunning or soulRunning
 end

 local function stop()
  frame:SetScript('OnUpdate',nil)
  elapsed=0
 end

 local function tick(_,dt)
  elapsed=elapsed+dt
  if not tween and elapsed<.05 then return end
  elapsed=0
  local now=GetTime()
  if deadline and deadline<=now then notify();return end
  if not paint(now)and (expiryTimer or not deadline)then stop()end
 end

 local function refresh()
  if ns.suspended then return end
  local now=GetTime()
  if ns.PreviewUntil and ns.PreviewUntil<=now then ns.PreviewUntil=nil end
  local amount,capacity=heldReading(true)
  state.max=capacity or 0
  state.active=ns.PreviewUntil~=nil or active~=nil
  local goal=capacity and capacity>0 and min(1,amount/capacity)or 0
  if goal~=(tween and tween.to or state.fraction)then
   if settings.segmentAnimation==false then state.fraction=goal;tween=nil
   else
    tween={start=now,from=state.fraction,to=goal,duration=goal==0 and .15 or .2}
   end
  end
  state.expiring=not state.active and tween~=nil
  local showAmount=state.active and not settings.hideText and (amount==nil or amount>0)
  if showAmount then
   local value=amount and (settings.abbreviated and amount>=1000 and ('%.1fk'):format(amount/1000)
    or tostring(floor(amount+.5)))or '?'
   if state.text~=value then text:SetText(value);state.text=value end
  end
  show(text,showAmount)
  local expiry=ns.PreviewUntil or active and active.expirationTime
  local soulExpiry=soul and soul.expirationTime
  if soulExpiry and (not expiry or soulExpiry<expiry)then expiry=soulExpiry end
  if deadline~=expiry then
   deadline=expiry
   if expiryTimer then
    expiryTimer.Clear()
    if expiry then expiryTimer.Schedule(max(.01,expiry-now),notify)end
   end
  end
  if paint(now)or not expiryTimer and deadline then frame:SetScript('OnUpdate',tick)
  else stop()end
 end

 function ns.OnChanged(alreadySynced)
  if not alreadySynced then ns.Sync()end
  refresh()
 end
 notify=function(alreadySynced)if not ns.suspended then ns.OnChanged(alreadySynced)end end

 function ns.Preview(wanted)
  ns.PreviewUntil=wanted and GetTime()+8 or nil
  notify()
 end

 function ns.ResetVisual()
  ns.PreviewUntil=nil
  deadline,tween=nil,nil
  lastLayout,lastFraction,lastContinuous=nil,nil,nil
  state.active,state.expiring,state.fraction=false,false,0
  if expiryTimer then expiryTimer.Clear()end
  stop()
  for _,bar in ipairs(bars)do show(bar,false)end
  if ns.Continuous then ns.Continuous(0)end
  show(text,false);show(shieldGate,false);show(soulGate,false)
 end

 function ns.ApplyVisual(width,height,spacing,curvature,horizontal,anchor,x,y,scale,count)
  count=max(2,min(32,floor(count)))
  local length=(count-1)*spacing
  local style=styles[settings.segmentStyle]or 'Rounded'
  local variant=horizontal and 'Horizontal'or ''
  local asset=style=='Rounded'and not horizontal and 'Segment.tga'or
   ('Textures\\Segment'..(style=='Rounded'and ''or style)..variant..'.tga')
  root:ClearAllPoints();root:SetPoint('CENTER',anchor,'CENTER',x,y)
  root:SetScale(scale)
  root:SetAlpha((settings.opacity or 100)/100)
  for i=1,count do
   local bar,texture=pill(i)
   local normalized=(i-1)/(count-1)
   local bend=math.sin(math.pi*normalized)*16*curvature
   local along=(normalized-.5)*length
   bar:ClearAllPoints()
   bar:SetPoint('CENTER',pills,'CENTER',horizontal and along or bend,horizontal and -bend or along)
   bar:SetSize(horizontal and height or width,horizontal and width or height)
   texture:SetTexture(media..asset)
   texture.resourceAngle=style=='Rounded'and 0 or
    max(-math.pi/9,min(math.pi/9,-math.atan(math.cos(math.pi*normalized)*16*curvature*math.pi/length)*.75))
   texture.resourceGeneration=(texture.resourceGeneration or 0)+1
  end
  for index,bar in ipairs({shieldGate,soulGate})do
   local offset=width/2+index*5
   bar:ClearAllPoints()
   bar:SetPoint('CENTER',root,'CENTER',horizontal and 0 or offset,horizontal and -offset or 0)
   bar:SetSize(horizontal and length or 2,horizontal and 2 or length)
   bar:SetOrientation(horizontal and 'HORIZONTAL'or 'VERTICAL')
  end
  text:ClearAllPoints()
  text:SetPoint('TOP',root,'CENTER',settings.textX or 0,(settings.textY or 0)-(horizontal and width or length)/2-5)
  text:SetFont(ns.fontPath or fontPath,settings.textFontSize or 16,outlines[settings.textOutline]or '')
  layout={count=count}
  ns.RefreshColors()
  notify()
 end

 local function absorbed(event,offset,...)
  if event=='SWING_DAMAGE'then return bounded(select(offset+5,...))end
  if event=='SPELL_DAMAGE'or event=='SPELL_PERIODIC_DAMAGE'or event=='RANGE_DAMAGE'then
   return bounded(select(offset+8,...))
  end
  if event=='ENVIRONMENTAL_DAMAGE'then return bounded(select(offset+6,...))end
  if event=='SWING_MISSED'or event=='SPELL_MISSED'or event=='RANGE_MISSED'then
   local kind,first,second=select(offset+(event=='SWING_MISSED'and 0 or 3),...)
   if kind=='ABSORB'then return bounded(first)or bounded(second)end
  end
 end

 function ns.CombatLog(...)
  if ns.suspended then return end
  local event=select(2,...)
  local sourceIndex,destIndex,offset=3,6,9
  if type(select(3,...))=='boolean'then
   sourceIndex=4
   if type(select(7,...))=='string'then destIndex,offset=7,10
   else destIndex,offset=8,12 end
  end
  local player=UnitGUID and UnitGUID('player')
  if not player or select(destIndex,...)~=player then return end
  local id,name=select(offset,...)
  if event=='SPELL_AURA_APPLIED'or event=='SPELL_AURA_REFRESH'then
   if select(sourceIndex,...)==player and type(id)=='number'and (shieldIDs[id]or name==foundShieldName)then
    local now=GetTime()
    local before=event=='SPELL_AURA_REFRESH'and observedAt and now-observedAt>.15 and ns.shieldExpires or nil
    pending={id=id,before=before,amount=ns.ReadCapacity(id),untilTime=now+1.5}
    record=nil;save()
    notify()
   end
   return
  end
  local amount=absorbed(event,offset,...)
  if not amount or amount==0 or not active and not pending then return end
  ns.Sync()
  if record then
   record.remaining=max(0,record.remaining-amount)
   save()
  end
  notify(true)
 end

 local function onEvent(_,event,...)
  if event=='COMBAT_LOG_EVENT_UNFILTERED'then
   if select('#',...)==0 and CombatLogGetCurrentEventInfo then ns.CombatLog(CombatLogGetCurrentEventInfo())
   else ns.CombatLog(...)end
  elseif (event~='UNIT_AURA'and event~='UNIT_ABSORB_AMOUNT_CHANGED')or (...)=='player'then
   notify()
  end
 end

 function ns.SetSuspended(wanted)
  wanted=not not wanted
  if ns.suspended==wanted then return end
  ns.suspended=wanted
  if wanted then
   ns.ResetVisual()
   for _,event in ipairs(subscriptions)do frame:UnregisterEvent(event)end
   if hasAbsorbEvent then frame:UnregisterEvent('UNIT_ABSORB_AMOUNT_CHANGED');hasAbsorbEvent=nil end
   frame:SetScript('OnEvent',nil)
  else
   for _,event in ipairs(subscriptions)do frame:RegisterEvent(event)end
   if UnitGetTotalAbsorbs then hasAbsorbEvent=pcall(frame.RegisterEvent,frame,'UNIT_ABSORB_AMOUNT_CHANGED')end
   frame:SetScript('OnEvent',onEvent)
  end
  show(root,not wanted)
 end

 if onNamespace then onNamespace(ns)end
 ns.SetSuspended(false)
 return ns
end
