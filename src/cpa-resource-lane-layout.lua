-- Stable nearest-free slots and pooled timing references on actual ribbon geometry.
do
local E=EpochModsStormscion;local R=E and E.Resources;local L=R and R.TimerLanes
if not L then return end
local API=R.LaneAPI;local keys=L.keys
local groups, swingGroups
local function buildGroups()
 groups={};swingGroups={};local c,db=L.config,L.db;local cfg=db.shield
 local merged=cfg.enabled and db.health.enabled and cfg.displayMode==2
 for _,key in ipairs(keys)do
  local slot=L.slots[key]
  if slot and slot.meter then
   slot.baseOffset=slot.offset;slot.lease=nil;slot.compactGroup=nil;slot.layoutSource=nil;slot.layoutHeld=nil
   if slot.available and slot.source~=1 and slot.independentAnchor~=key then
    local side=slot.ownerEdge or(slot.offset<0 and-1 or 1)
    local owner=slot.physicalOwner or(slot.ownerCenter and slot.owner or slot.meter.kind)
    if merged and owner=='shield'then owner='health'end
    local groupKey=owner..side
    local independent=slot.independentAnchor and L.slots[slot.independentAnchor]
    local ownerWidth=independent and L.WidthFor(independent.source,independent.items,c)
     or db[slot.physicalOwner or slot.owner or slot.meter.kind].width
    local edge=slot.ownerCenter and(slot.ownerCenter-slot.meter.geometry.offset+side*ownerWidth/2)or side*db[slot.meter.kind].width/2
    local width=L.WidthFor(slot.source,slot.items,c)
    if not slot.ownerCenter and key=='shieldFree'and not merged and R.Shield.IsActive()then
     groupKey='shield'..side;edge=slot.offset-side*(c.gap+width/2)
    elseif not slot.ownerCenter and key=='shared'and not merged and R.Shield.IsActive()and db[slot.meter.kind].enabled==false then
     -- With its attached HP/mana hidden, the shield owns the inner boundary.
     side=-side;groupKey='shield'..side;edge=slot.offset-side*(c.gap+width/2)
    end
    local g=groups[groupKey]
    if not g then g={side=side,edge=edge,width=width,leases={},slots={},ordered={},placed={},owner=owner,meter=slot.meter,independent=independent};groups[groupKey]=g else g.width=math.max(g.width,width)end
    g.slots[#g.slots+1]=slot
    slot.compactGroup=g;slot.compactWidth=width
    if slot.source==9 then g.swing=slot elseif slot.source==2 then g.cast=slot end
    for _,item in ipairs(slot.items or{})do
     if item.type=='timer'then
      if item.source==9 then g.swing=slot elseif item.source==2 then g.cast=slot end
     end
    end
   end
  end
 end
 for _,g in pairs(groups)do
  if g.swing and g.cast and g.side*(g.cast.baseOffset-g.swing.baseOffset)>0 then
   swingGroups[#swingGroups+1]=g
  end
 end
end
local function move(slot,offset)
 if slot.offset==offset then return false end
 slot.offset=offset
 if slot.fill then for _,stroke in ipairs({slot.fill,slot.back})do
  local value=stroke.gate:GetValue();stroke.laneOffset=L.ContentOffset(slot,stroke.width);API.Layout(slot.proxy,stroke,1);stroke.gate:SetReverseFill(false);stroke.gate:SetValue(value)
 end end
 return true
end
local function closeSwingGaps()
 for _,g in ipairs(swingGroups)do
  local swing=g.swing
  local visible=swing.host and swing.host:IsShown()
  local shift=visible and 0 or g.side*(swing.compactWidth+L.config.gap)
  for _,slot in ipairs(g.slots)do
   if g.side*(slot.baseOffset-swing.baseOffset)>0 then
    slot.wantedOffset=slot.baseOffset-shift
   end
  end
 end
end
local function statusSize(slot,now,scale)
 if slot.castFadeOffset then return slot.castFadeReadout end
 local source,state=slot.playingSource or slot.source,slot.selected
 if (source==2 and not (R.CastFX and R.CastFX.result))or ((source==9 or source==10)and state and not state.ready and state.expires>now)then
  if not L.ValueWanted(slot.key,L.db[slot.meter.kind].textEnabled)then return 0 end
  return R.ReadoutCrossSize(slot.meter,true)
 end
 if L.DurationIconWanted and L.DurationIconWanted(slot,now,API.Preview())then
  local width=slot.activeWidth
  return R.ResourceIconSize(width,scale)+(slot.iconRing and 2*width or 0),true
 end
 return 0
end
local function outward(a,b)return a.outward<b.outward or(a.outward==b.outward and a.key<b.key)end
local function holdCycle(slot,source,now,castName,castStart,kind)
 local state=slot.selected
 local identity,finish,progress
 if source==2 then
  -- Keep the last native identity during the wait for a cast result event.
  if castName then identity,progress=castName,castStart
  elseif slot.layoutSource==2 then
   identity,progress,kind=slot.layoutIdentity,slot.layoutProgress,slot.layoutKind
  end
 elseif source==3 then
  finish=API.FiveSecondExpiry();identity=finish
 elseif source==12 or source==13 then
  progress=state and state.progress
 elseif state and state.duration and state.duration>0 and not state.ready then
  identity=state.cycle or state.id
  kind=state.kind
  finish=state.expires
 end
 local continuing=slot.layoutSource==source and slot.layoutItem==slot.currentItem
  and slot.layoutIdentity==identity and slot.layoutKind==kind
 local active
 if source==2 then
  active=identity~=nil
  continuing=continuing and slot.layoutProgress==progress
 elseif source==12 or source==13 then
  active=progress~=nil and(progress<1 or state.fillAlpha>0)
  continuing=continuing and progress and slot.layoutProgress and progress>=slot.layoutProgress
 else
  active=finish and finish>now
  continuing=continuing and slot.layoutFinish and slot.layoutFinish>now
 end
 slot.layoutSource=active and source or nil
 slot.layoutItem,slot.layoutIdentity,slot.layoutKind=slot.currentItem,identity,kind
 slot.layoutFinish,slot.layoutProgress=finish,progress
 return active and continuing
end
local function clearance(slot,other,gap,labelGap)
 local distance=(slot.activeWidth+other.activeWidth)/2+gap
 if slot.readoutCross>0 and other.readoutCross>0 then
  distance=math.max(distance,(slot.readoutCross+other.readoutCross)/2+labelGap)
 end
 return distance
end
local function spaceReadouts(g,now)
 local side,ordered=g.side,g.ordered
 local n,changed=0,false
 for _,slot in ipairs(g.slots)do
  if slot.compactActive then
   local source=slot.playingSource or slot.source
   local width=L.CurrentWidth(source)
   slot.activeWidth=width
   slot.contentShift=L.ContentOffset(slot,width)-slot.offset
   slot.outward=side*((slot.castFadeOffset or slot.wantedOffset)+slot.contentShift)
   n=n+1;ordered[n]=slot
  else
   slot.readoutCross=0
   if move(slot,slot.wantedOffset)then changed=true end
  end
 end
 for i=#ordered,n+1,-1 do ordered[i]=nil end
 if n==0 then return changed end
 if n>1 then table.sort(ordered,outward)end
 local m=g.meter
 local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
 local gap=3/math.max(.01,scale)
 local barEdge=side*g.edge
 local labelEdge
 local independent=g.independent
 if independent then
  if independent.readoutCross>0 then labelEdge=independent.readoutCross/2 end
 elseif g.owner==m.kind then
  local size=R.ReadoutCrossSize(m,false)
  if size>0 then
   labelEdge=side*R.MeterLabelOffset(m,size)+size/2
  end
 end
 local placed=g.placed
 local fixed=0
 for i=1,n do
  local slot=ordered[i]
  local size,icon=statusSize(slot,now,scale)
  slot.readoutCross,slot.layoutIcon=size,icon
  if slot.layoutHeld then
   slot.layoutPosition=side*(slot.offset+slot.contentShift)
   fixed=fixed+1;placed[fixed]=slot
  end
 end
 local reserve=L.config.compact or fixed>0
 for i=1,n do
  local slot=ordered[i]
  local half=slot.activeWidth/2
  local position=slot.castFadeOffset and slot.outward or math.max(slot.outward,barEdge+L.config.gap+half)
  local size,icon=slot.readoutCross,slot.layoutIcon
  if slot.layoutHeld then position=slot.layoutPosition end
  if size>0 then
   local edge=labelEdge
   local row=g.owner==m.kind and m.statusIcons
   if icon and row and row:IsVisible() and R.VisibleResourceMeter(m) and not m.geometry.horizontal then
    edge=math.max(edge or -math.huge,side*R.MeterLabelOffset(m,0)+row:GetWidth()/2)
   end
   if edge and not slot.layoutHeld then position=math.max(position,edge+gap+size/2)end
   if not reserve then labelEdge=math.max(labelEdge or -math.huge,position+size/2)end
  end
  if reserve and not slot.layoutHeld then
   -- Reserve the rendered positions before packing, including space consumed
   -- by readouts. A new timer can fit into a hole without displacing its neighbor.
   local prior
   repeat
    prior=position
    for j=1,fixed do
     local other=placed[j]
     local distance=clearance(slot,other,L.config.gap,gap)
     local lower,upper=other.layoutPosition-distance,other.layoutPosition+distance
     if position>lower and position<upper then position=upper end
    end
   until position==prior
   slot.layoutPosition=position
   fixed=fixed+1;placed[fixed]=slot
  end
  if not reserve then barEdge=math.max(barEdge,position+half)end
  if not slot.layoutHeld and move(slot,side*position-slot.contentShift)then changed=true end
 end
 for i=#placed,fixed+1,-1 do placed[i]=nil end
 return changed
end
local function innerEdge(m,side)
 local geo=m.geometry
 local curve=math.max(0,side*16*geo.curvature*geo.mirror)
 local body,label=-math.huge,-math.huge
 local heldNear,heldFar=math.huge,-math.huge
 if R.VisibleResourceMeter(m)then body=L.db[m.kind].width/2+curve end
 local size=R.ReadoutCrossSize(m,false)
 if size>0 then label=side*R.MeterLabelOffset(m,size)+size/2 end
 for _,slot in pairs(L.slots)do
  local anchored=slot.independentAnchor==slot.key
  if slot.meter==m and slot.available and(slot.compactGroup or anchored)and slot.compactActive then
   local cross=side*(slot.offset+slot.contentShift)
   body=math.max(body,cross+slot.activeWidth/2+curve)
   if slot.readoutCross and slot.readoutCross>0 then label=math.max(label,cross+slot.readoutCross/2)end
   if slot.layoutHeld then
    local half=math.max(slot.activeWidth/2+16*math.abs(geo.curvature*geo.mirror),(slot.readoutCross or 0)/2)
    heldNear=math.min(heldNear,cross-half);heldFar=math.max(heldFar,cross+half)
   end
  end
 end
 local origin=side*geo.offset
 return origin+body,origin+label,origin+heldNear,origin+heldFar
end
local function moveMeter(m,shift)
 if shift==m.readoutBankShift then return end
 m.readoutBankShift=shift
 local scale=m.root:GetScale()
 local x,y=L.db.parallelX/scale,L.db.parallelY/scale
 if m.geometry.horizontal then y=y-shift else x=x+shift end
 m.root:ClearAllPoints();m.root:SetPoint('CENTER',UIParent,'CENTER',x,y)
end
local function spaceBanks(heldHealth,heldMana)
 if R.IsUnlocked()then return end -- The user owns the drag anchor while arranging the group.
 local health,mana=R.meters.health,R.meters.mana
 local side=health.geometry.offset<mana.geometry.offset and 1 or -1
 local healthBody,healthLabel,healthNear,healthFar=innerEdge(health,side)
 local manaBody,manaLabel,manaNear,manaFar=innerEdge(mana,-side)
 local scale=health.root.GetEffectiveScale and health.root:GetEffectiveScale()or health.root:GetScale()
 local gap=3/math.max(.01,scale)
 local overlap=math.max(healthBody+manaBody,healthLabel+manaLabel)+gap
 local healthShift,manaShift=math.max(0,overlap/2),math.max(0,overlap/2)
 if heldHealth then healthShift=-side*(health.readoutBankShift or 0)end
 if heldMana then manaShift=side*(mana.readoutBankShift or 0)end
 if heldHealth and not heldMana then manaShift=math.max(0,overlap-healthShift)end
 if heldMana and not heldHealth then healthShift=math.max(0,overlap-manaShift)end
 -- If both banks are held and a new lane would intersect the other bank, make
 -- room on each bank's own side of the held bars. Counter the anchor movement
 -- on those bars so their rendered curves stay in place.
 local expanded=heldHealth and heldMana and overlap>healthShift+manaShift+.00001
 if expanded then
  local extra=(overlap-healthShift-manaShift)/2
  local healthLimit=math.min(healthNear-healthShift,manaShift-manaFar)
  local manaLimit=math.min(manaNear-manaShift,healthShift-healthFar)
  local healthExtra=math.max(extra,math.max(healthBody,healthLabel)-healthShift-healthLimit+gap)
  local manaExtra=math.max(extra,math.max(manaBody,manaLabel)-manaShift-manaLimit+gap)
  for _,key in ipairs(keys)do
   local lane=L.slots[key]
   if lane and lane.layoutHeld then
    local delta=lane.meter==health and side*healthExtra or -side*manaExtra
    move(lane,lane.offset+delta)
    if lane.castFadeOffset then lane.castFadeOffset=lane.offset end
   end
  end
  healthShift=healthShift+healthExtra;manaShift=manaShift+manaExtra
 end
 moveMeter(health,-side*healthShift);moveMeter(mana,side*manaShift)
 return expanded
end
function L.HoldCastLayout(result)
 if not L.enabled then return end
 for _,m in pairs(R.meters)do
  local cast=m.cast
  local slot=L.slots[cast.timerKey]
  if cast.laneOffset~=nil and cast.gate:IsShown()and slot and slot.meter==m then
   result.laneSlot=slot
   slot.castFadeOffset,slot.castFadeReadout=slot.offset,slot.readoutCross or 0
   return
  end
 end
end
local function compact(now)
 if E.CountSample then E.CountSample('resourceLayouts')end
 if not groups then buildGroups()end
 now=now or GetTime()
 local castSlot
 local fading=R.CastFX and R.CastFX.result
 local heldSlot=fading and fading.laneSlot
 local preview=API.Preview()
 local castRunning=API.CastRunning()
 local castName,castStart,_,castChannel
 if not preview and castRunning and not heldSlot then
  castName,castStart,_,castChannel=R.ReadActiveCast()
 end
 local heldHealth,heldMana
 -- Release first, so simultaneous starts see every available hole.
 for _,key in ipairs(keys)do local slot=L.slots[key]
  if slot and(slot.compactGroup or slot.independentAnchor==key)then
   local source=slot.playingSource or slot.source
   slot.compactActive=slot==heldSlot or source==2 and(preview or castRunning)or(source~=2 and slot.host and slot.host:IsShown())or false
   if slot~=heldSlot then slot.castFadeOffset,slot.castFadeReadout=nil,nil end
   slot.wantedOffset=slot.baseOffset
   if slot.independentAnchor==key then
    if source==11 and slot.comboHost and slot.comboHost:IsShown()then slot.compactActive=true end
    slot.activeWidth=L.CurrentWidth(source)
    slot.contentShift=0
    local root=slot.meter.root
    local scale=root.GetEffectiveScale and root:GetEffectiveScale()or root:GetScale()
    slot.readoutCross=slot.compactActive and statusSize(slot,now,scale)or 0
   end
   slot.layoutHeld=slot==heldSlot
   if slot.compactActive and not preview and not slot.layoutHeld then
    slot.layoutHeld=holdCycle(slot,source,now,castName,castStart,source==2 and castChannel or nil)
   else slot.layoutSource=nil end
   if slot.layoutHeld then
    if slot.meter.kind=='health'then heldHealth=true else heldMana=true end
   elseif slot.lease then slot.compactGroup.leases[slot.lease]=nil;slot.lease=nil end
  end
 end
 for _,key in ipairs(keys)do local slot=L.slots[key]
  if L.config.compact and slot and slot.compactGroup and slot.compactActive then
   local g=slot.compactGroup
   if not slot.lease then local n=1;while g.leases[n]do n=n+1 end;g.leases[n]=slot;slot.lease=n end
   local width=L.CurrentWidth(slot.playingSource or slot.source)
   slot.wantedOffset=g.edge+g.side*(L.config.gap+width/2+(slot.lease-1)*(g.width+L.config.gap))
  end
  if slot and slot.independentAnchor==key and not slot.layoutHeld then move(slot,slot.baseOffset)end
  if slot and slot.available and(slot.playingSource or slot.source)==2 and not castSlot then castSlot=slot end
 end
 if not L.config.compact then closeSwingGaps()end
 local displayedCast=heldSlot or castSlot
 local priorCastOffset=displayedCast and displayedCast.offset
 for _,g in pairs(groups)do spaceReadouts(g,now)end
 -- The lane offset and its meter anchor both contribute to the rendered position.
 local expanded=spaceBanks(heldHealth,heldMana)
 if expanded then
  for _,g in pairs(groups)do spaceReadouts(g,now)end
 end
 if displayedCast and displayedCast.offset~=priorCastOffset then
  if heldSlot then
   local m=heldSlot.meter
   for _,stroke in ipairs({m.cast,m.cast.track,m.cast.sparkStroke})do
    stroke.laneOffset=L.ContentOffset(heldSlot,stroke.width);API.Layout(m,stroke,1)
   end
  else
   L.routeDirty=true;L.RouteListCast(castSlot)
  end
  if expanded then R.CastFX.Tick(now)end
 end
end
L.UpdateCompaction=compact
local function hideMarker(stroke,key)
 local marker=stroke and stroke[key];if marker and marker.shown then marker.host:Hide();marker.shown=false end
end
-- The optional paladin twist reference retains its original presentation.
local function marker(stroke,key,f,parent,wanted)
 if not wanted or not stroke or not stroke.bounds then hideMarker(stroke,key);return end
 local m=stroke[key]
 if not m then
  m={};stroke[key]=m
  m.host=CreateFrame('Frame',nil,parent);m.host:SetAllPoints(parent);m.host:EnableMouse(false)
  m.line=m.host:CreateTexture(nil,'OVERLAY');m.line:SetTexture('Interface\\AddOns\\EpochModsStormscion\\Media\\Shield\\Segment.tga')
  m.line:SetBlendMode('BLEND') -- Feathered mask blends into the underlying fill.
  m.line:SetVertexColor(1,.72,.15,1)
 end
 local level=math.max(parent:GetFrameLevel(),stroke.clip:GetFrameLevel())+1
 if m.level~=level then m.host:SetFrameLevel(level);m.level=level end
 local scale=parent.GetEffectiveScale and parent:GetEffectiveScale()or 1;local px=1/math.max(.01,scale)
 local alpha=L.FillOpacity(stroke.timerKey)*.8
 if m.alpha~=alpha then m.line:SetAlpha(alpha);m.alpha=alpha end
 local width=stroke.width or 4
 if m.bounds~=stroke.bounds or m.f~=f or m.width~=width or m.scale~=scale then
  local half=.7*px
  local ax,ay,bx,by,tx,ty=API.CrossSection(stroke,f,2*half)
  if not ax then hideMarker(stroke,key);return end
  local dx,dy=bx-ax,by-ay;local length2=dx*dx+dy*dy
  local left=math.min(ax-tx*half,ax+tx*half,bx-tx*half,bx+tx*half)
  local right=math.max(ax-tx*half,ax+tx*half,bx-tx*half,bx+tx*half)
  local bottom=math.min(ay-ty*half,ay+ty*half,by-ty*half,by+ty*half)
  local top=math.max(ay-ty*half,ay+ty*half,by-ty*half,by+ty*half)
  -- Inverse affine UVs on a bounding region render the thin angled line
  -- on original335. Reuse the existing rounded mask and transparent margins.
  local function uv(x,y)
   local vx,vy=x-ax,y-ay
   return 6/128+116/128*(vx*dx+vy*dy)/length2,4/32+24/32*(.5+(vx*tx+vy*ty)/(2*half))
  end
  local a,b=uv(left,top);local c,d=uv(left,bottom);local e,g=uv(right,top);local h,i=uv(right,bottom)
  m.line:ClearAllPoints();m.line:SetPoint('BOTTOMLEFT',stroke.root,'CENTER',left,bottom)
  m.line:SetSize(right-left,top-bottom);m.line:SetTexCoord(a,b,c,d,e,g,h,i)
  m.bounds,m.f,m.width,m.scale=stroke.bounds,f,width,scale
  m.ax,m.ay,m.bx,m.by,m.tx,m.ty=ax,ay,bx,by,tx,ty;m.halfThickness=half
  m.x,m.y=(ax+bx)/2,(ay+by)/2
 end
 if not m.shown then m.host:Show();m.shown=true end
end
local function band(stroke,key,from,to,reverse,parent,wanted,opacity)
 if not wanted or not stroke or not stroke.bounds then hideMarker(stroke,key);return end
 local b=stroke[key]
 if not b then
  b={textures={}};stroke[key]=b;b.host=CreateFrame('Frame',nil,parent)
  b.host:SetAllPoints(parent);b.host:EnableMouse(false)
 end
 local level=math.max(parent:GetFrameLevel(),stroke.clip:GetFrameLevel())+1
 if b.level~=level then b.host:SetFrameLevel(level);b.level=level end
 local alpha=L.FillOpacity(stroke.timerKey)
 if b.alpha~=alpha then b.host:SetAlpha(alpha);b.alpha=alpha end
 API.Band(stroke,b,from,to,reverse,opacity)
 if not b.shown then b.host:Show();b.shown=true end
end
local function timing(stroke,length,reverse,parent,wanted)
 if not wanted or not stroke or not stroke.bounds then
  hideMarker(stroke,'timingZone');hideMarker(stroke,'endGlow');return
 end
 local span=math.min(1,.3/math.max(.00001,length))
 band(stroke,'timingZone',reverse and 0 or 1-span,reverse and span or 1,reverse,parent,true,.16)
 local g=stroke.bounds;local total=g.horizontal and g.right-g.left or g.top-g.bottom
 local scale=parent.GetEffectiveScale and parent:GetEffectiveScale()or 1
 local cap=math.min(1,3/math.max(.01,total*scale)) -- Three physical pixels, softly feathered.
 band(stroke,'endGlow',reverse and 0 or 1-cap,reverse and cap or 1,reverse,parent,true,.30)
end
local function readout(slot,now)
 local text=slot.swingText;local state=slot.selected;local s=L.db[slot.meter.kind]
 local wanted=slot.host and slot.host:IsShown()and state and state.duration>0 and not state.ready and state.expires>now and L.ValueWanted(slot.key,s.textEnabled)
 if not wanted then if text and text:IsShown()then text:Hide()end;return end
 if not text then text=slot.host:CreateFontString(nil,'OVERLAY');text:SetJustifyH('CENTER');slot.swingText=text end
 local r,g,b=slot.fill.laneColorR,slot.fill.laneColorG,slot.fill.laneColorB
 local alpha=L.FillOpacity(slot.key)
 if text.swingR~=r or text.swingG~=g or text.swingB~=b or text.swingA~=alpha then text:SetTextColor(r,g,b,alpha);text.swingR,text.swingG,text.swingB,text.swingA=r,g,b,alpha end
 if text.swingBounds~=slot.fill.bounds then
  text.swingX,text.swingY=API.EdgePoint(slot.fill,0)
  text.swingBounds=slot.fill.bounds
 end
 R.PlaceTimerReadout(text,slot.meter,slot.host,text.swingX,text.swingY,state.expires-now,true)
 if not text:IsShown()then text:Show()end
end
local function guides(now)
 local c=L.config;local on=c and c.timingGuides==true
 for _,m in pairs(R.meters)do
  local cast=m.cast;local duration=cast and cast.gate.resourceDuration
  local length=duration and duration.length or(API.Preview()and 2)
  local active=on and L.db.castEnabled and cast and cast.gate:IsShown()and(cast.active or API.Preview())and not(R.CastFX and R.CastFX.result)and length and length>0
  timing(cast,length,cast and cast.gate.resourceDirection==1,m.castLayer,active)
 end
 for _,slot in pairs(L.slots)do if slot.fill then
  local source=slot.playingSource or slot.source;local state=slot.selected
  local swing=L.enabled and(source==9 or source==10)and slot.host:IsShown()and(state or API.Preview())
  local length=state and state.duration>0 and state.duration or 2
  timing(slot.fill,length,false,slot.host,on and swing)
  local twist=swing and source==9 and c.sealTwistGuide and select(2,UnitClass('player'))=='PALADIN'and(not state or state.kind~='ranged')
  marker(slot.fill,'twistGuide',1-math.min(1,.4/length),slot.host,twist)
  if swing and state then readout(slot,now)elseif slot.swingText and slot.swingText:IsShown()then slot.swingText:Hide()end
 end end
end
local tick=L.Tick
L.Tick=function(now)local alive=tick(now);if L.enabled and L.db.enabled and not R.IsDisplaySuspended()then compact(now)end;guides(now);return alive end
local apply=L.Apply
L.Apply=function(...)
 local result=R.CastFX and R.CastFX.result
 if result then result.laneSlot=nil end
 groups=nil;local a,b=apply(...);guides(GetTime());return a,b
end
-- Route cold casts synchronously, before the frame can draw the old slot.
local function afterEvent(event,unit)
 if unit~='player'or event:sub(1,15)~='UNIT_SPELLCAST_'or not L.enabled or R.IsDisplaySuspended()then return end
 if event=='UNIT_SPELLCAST_DELAYED'or event=='UNIT_SPELLCAST_CHANNEL_UPDATE'then
  -- Pushback may revise the native start timestamp within the same cast.
  local name,start,_,channel=R.ReadActiveCast()
  for _,slot in pairs(L.slots)do
   if slot.layoutSource==2 and slot.layoutIdentity==name and slot.layoutKind==(channel or nil)then slot.layoutProgress=start end
  end
 end
 L.Tick(GetTime())
end
local native=R.events:GetScript('OnEvent')
R.events:SetScript('OnEvent',function(self,event,unit,...)native(self,event,unit,...);afterEvent(event,unit)end)
local handle=R.HandleEvent
R.HandleEvent=function(event,unit,...)handle(event,unit,...);afterEvent(event,unit)end
end
