-- Pooled original-client cast glow. This chunk shares the resource module scope.
local FX={pools={}}
HUD.CastFX=FX
function HUD.SegmentAppearance(m,s,spacing,density)
 local pixelToUI=E.ClientCompat.PixelToUIUnitFactor()
 local effective=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
 local pixels=math.max(.001,effective/pixelToUI)
 local width,height=s.width,s.height*density
 local body=({24/32,26/32,25/32})[s.style]or 24/32
 local pitch=spacing*pixels
 -- Preserve body pixels when a dense layout cannot fit the full requested gap.
 local minBody=density<.8 and 2 or 1
 local clearance=math.min(1,math.max(0,pitch-minBody))
 -- Budget an actual screen-pixel gap, rather than relying on texture padding.
 local gap=math.min((db.segmentGapPixels or 2)*math.min(1,density),math.max(0,pitch-minBody))
 local canvasLimit=math.max(1,pitch-gap,math.min(pitch,minBody))/(body*pixels)
 height=math.min(math.max(height,math.min(pitch,minBody)/(body*pixels)),canvasLimit)
 if pixels<1 then
  width=math.max(1,math.floor(width*pixels+.5))/pixels
 end
 -- One extra visible body pixel, independent of UI scale and asset padding.
 -- Keep the accepted centers/width and leave at least one pixel of clear gap.
 height=math.min(height+(db.segmentThicknessPixels or 1)/(body*pixels),math.max(1,pitch-clearance)/(body*pixels))
 local prefix=[[Interface\AddOns\EpochModsStormscion\Media\Shield\]]
 local horizontal=m.geometry.horizontal
 local file=({'Segment.tga','Textures\\SegmentChevron.tga','Textures\\SegmentCurved.tga'})[s.style]
 if horizontal then file='Textures\\'..({'SegmentHorizontal.tga','SegmentChevronHorizontal.tga','SegmentCurvedHorizontal.tga'})[s.style]end
 local fallback=prefix..file
 if pixels<1 then
  local footprint=math.min(128/math.max(1,width*pixels),64/math.max(1,height*pixels))
  -- Keep at least eight texels on the short axis of the actual asset.
  local level=math.max(2,math.min(3,math.floor(math.log(footprint)/math.log(2))))
  local shape=({'Rounded','Chevron','Curved'})[s.style]
  file='Textures\\Scaled\\Segment'..shape..(horizontal and'Horizontal'or'')..string.format('%d',128/2^level)..'.tga'
 end
 m.segmentEndPadding=height*body/2
 return width,height,prefix..file,fallback
end
function HUD.SetPillArtwork(seg,preferred,fallback)
 local back=seg.back
 if back:SetTexture(preferred)==false or not back:GetTexture()then
  preferred=fallback
  if back:SetTexture(preferred)==false or not back:GetTexture()then
   preferred=[[Interface\Buttons\WHITE8X8]]
   back:SetTexture(preferred)
  end
 end
 seg.bar:SetStatusBarTexture(preferred)
end
-- Sample the visible rim of each segment texture. The horizontal assets
-- rotate that same rim to the right edge.
local glimmerStops={0,.14,.29,.42}
local glimmerAlpha={.8,.27,.055,0}
local glimmerRim={
 {.359,.359,.359,.266},
 {.391,.328,.234,.172},
 {.391,.391,.359,.234},
}
function HUD.LayoutEndGlimmer(m,bar,style,angle)
 local host=m.endGlimmer
 if not db.segmentEndGlimmer then if host then host:Hide()end;return end
 if not host then
  host=CreateFrame('Frame',nil,m.visual);m.endGlimmer=host
  host:SetAllPoints(m.visual);host:SetFrameLevel(m.visual:GetFrameLevel()+4);host:EnableMouse(false)
  host.parts={}
  for i=1,6 do
   local texture=host:CreateTexture(nil,'OVERLAY');host.parts[i]=texture
   texture:SetTexture([[Interface\Buttons\WHITE8X8]])
  end
 end
 if not bar then return end
 local horizontal=m.geometry.horizontal
 local width,height=bar:GetWidth(),bar:GetHeight()
 local c,s=math.cos(angle),math.sin(angle)
 local thickness=math.min(2,1/math.max(.01,host:GetEffectiveScale()))
 local rim=glimmerRim[style]or glimmerRim[1]
 local function point(i,side)
  local across=glimmerStops[i]*side
  local x,y=across*width,rim[i]*height
  if horizontal then x,y=rim[i]*width,across*height end
  return c*x-s*y,s*x+c*y
 end
 for i=1,6 do
  local side=i<=3 and-1 or 1
  local j=(i-1)%3+1
  local x1,y1=point(j,side);local x2,y2=point(j+1,side)
  local span=math.abs(horizontal and(y2-y1)or(x2-x1))
  local forward=horizontal and y1<y2 or not horizontal and x1<x2
  local a,b=glimmerAlpha[j],glimmerAlpha[j+1]
  if not forward then a,b=b,a end
  local texture=host.parts[i]
  texture:ClearAllPoints();texture:SetPoint('CENTER',bar,'CENTER',(x1+x2)/2,(y1+y2)/2)
  texture:SetSize(horizontal and thickness or math.max(.01,span),horizontal and math.max(.01,span)or thickness)
  texture:SetGradientAlpha(horizontal and'VERTICAL'or'HORIZONTAL',1,1,1,a,1,1,1,b)
 end
 host:Show()
end
function HUD.RibbonPoint(m,t,extra,width)
 extra=extra or 0;width=width or 4
 local g=m.geometry;local padding=m.segmentEndPadding or db[m.kind].height*.75/2
 if m.ribbonGeometry~=g or m.ribbonPadding~=padding then
  m.ribbonGeometry=g;m.ribbonPadding=padding;m.ribbonPoints={}
 end
 local group=m.ribbonPoints[extra];if not group then group={};m.ribbonPoints[extra]=group end
 local map=group[width]
 if not map then
  local function axes(at)
   local x,y=CurvePoint(m,at,extra)
   if g.horizontal then return x,y else return y,x end
  end
  local a,ax=axes(0);local b,bx=axes(1)
  local first,fx=axes(1/LINE_STEPS);local last,lx=axes(1-1/LINE_STEPS)
  local rawSpan=b-a
  if math.abs(rawSpan)<.00001 then return CurvePoint(m,t,extra)end
  local length=(COUNT-1)*g.spacing+2*padding
  local lo,hi=0,0
  -- A ribbon is a strip with finite thickness. Solve its end-center inset so
  -- the actual quad caps, not merely center points, meet the pill outer edges.
  for _=1,5 do
   local scale=(length-lo-hi)/rawSpan
   local dy,dx=(first-a)*scale,fx-ax
   lo=width/2*math.abs(dx)/math.max(.00001,math.sqrt(dx*dx+dy*dy))
   dy,dx=(b-last)*scale,bx-lx
   hi=width/2*math.abs(dx)/math.max(.00001,math.sqrt(dx*dx+dy*dy))
  end
  map={from=a,span=rawSpan,start=-length/2+lo,length=length-lo-hi};group[width]=map
 end
 local x,y=CurvePoint(m,t,extra)
 local along=g.horizontal and x or y
 along=map.start+(along-map.from)/map.span*map.length
 if g.horizontal then return along,y else return x,along end
end
local SPARK=[[Interface\CastingBar\UI-CastingBar-Spark]]
local function clamp(v)return math.max(0,math.min(1,v))end
local function fraction(gate)
 local low,high=gate:GetMinMaxValues()
 return clamp(((gate.resourceValue or 0)-low)/math.max(.00001,high-low))
end
local function glow(parent,tip)
 local t=parent:CreateTexture(nil,'OVERLAY')
 t:SetTexture(tip and [[Interface\AddOns\EpochModsStormscion\Media\CPA\CastGlow.tga]]or SPARK)
 t:SetBlendMode('ADD');t:Hide();return t
end
local function pool(m)
 local p=FX.pools[m];if p then return p end
 local host=CreateFrame('Frame',nil,m.castLayer);host:SetAllPoints(m.root);host:SetFrameLevel(m.castLayer:GetFrameLevel()+8);host:EnableMouse(false)
 p={host=host,head=glow(host,true),halo=glow(host,true),tail={},burst={}}
 for i=1,4 do p.tail[i]=glow(host,true)end
 for i=1,18 do p.burst[i]=glow(host)end
 FX.pools[m]=p;return p
end
local function curvePosition(m,f)
 return ribbonEdgePoint(m.cast,f)
end
local function place(t,m,f,size,r,g,b,alpha,dx,dy,along)
 f=clamp(f)
 local offset=(db.castSide==1 and -1 or 1)*m.geometry.outside*(db[m.kind].width/2+6)
 local x,y
 if t.fxFraction==f and t.fxGeometry==m.geometry and t.fxBounds==m.cast.bounds and t.fxWidth==db.castWidth and t.fxOffset==offset then
  x,y=t.fxCurveX,t.fxCurveY
 else
  local p=FX.pools[m]
  if p and(t==p.head or t==p.halo or along)then
   if p.centerFraction~=f or p.centerBounds~=m.cast.bounds then
    p.centerX,p.centerY=ribbonSparkPoint(m.cast,f);p.centerFraction=f;p.centerBounds=m.cast.bounds
   end
   x,y=p.centerX,p.centerY
  else x,y=curvePosition(m,f)end
  t.fxFraction=f;t.fxGeometry=m.geometry;t.fxBounds=m.cast.bounds;t.fxWidth=db.castWidth;t.fxOffset=offset;t.fxCurveX=x;t.fxCurveY=y
 end
 x=x+(dx or 0);y=y+(dy or 0)
 if t.fxX~=x or t.fxY~=y then t:ClearAllPoints();t:SetPoint('CENTER',m.root,'CENTER',x,y);t.fxX=x;t.fxY=y end
 local width,height=size,size
 if along then
  if m.geometry.horizontal then width,height=along,size else height=along end
  if t.fxHorizontal~=m.geometry.horizontal then
   if m.geometry.horizontal then t:SetTexCoord(0,1,1,1,0,0,1,0)else t:SetTexCoord(0,1,0,1)end
   t.fxHorizontal=m.geometry.horizontal
  end
 end
 if t.fxWidthSize~=width or t.fxHeightSize~=height then
  t:SetWidth(width);t:SetHeight(height);t.fxSize=size;t.fxWidthSize=width;t.fxHeightSize=height
 end
 alpha=clamp(alpha)
 if t.fxR~=r or t.fxG~=g or t.fxB~=b or t.fxAlpha~=alpha then
  t:SetVertexColor(r,g,b,alpha);t.fxR=r;t.fxG=g;t.fxB=b;t.fxAlpha=alpha
 end
 if not t:IsShown()then t:Show()end
end
local function hideComet(p)
 if p.head:IsShown()then p.head:Hide()end;if p.halo:IsShown()then p.halo:Hide()end;for _,t in ipairs(p.tail)do if t:IsShown()then t:Hide()end end
end
local function comet(m,p,f,alpha)
 local size=db.castWidth
 local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or 1
 local px=1/math.max(.01,scale)
 local strength=(db.castSparkOpacity or 90)/100*alpha
 if HUD.HorizontalTimers and HUD.HorizontalTimers.ResourceSpark then strength=select(2,HUD.HorizontalTimers.ResourceSpark(db))*alpha end
 local length=(db.castTrailLength or 18)/100
 for i,t in ipairs(p.tail)do
  local lag=i/#p.tail;local at=f-lag*length
  if at>=0 then place(t,m,at,size,1,.68+.18*(1-lag),.12,strength*.18*(1-lag)^1.7,nil,nil,3*px)else if t:IsShown()then t:Hide()end end
 end
 place(p.halo,m,f,size*1.25,1,.74,.23,strength*.22,nil,nil,5*px)
 place(p.head,m,f,size*1.1,1,1,.85,strength*.65,nil,nil,2.5*px)
end
do
local function readoutWidth(text,geometry,height)
 if not (text and text.GetText and text.GetStringWidth)then return 0 end
 local value=text:GetText()
 if text.resourceWidthValue~=value or text.resourceWidthGeometry~=geometry or text.resourceWidthHeight~=height then
  text.resourceWidthValue,text.resourceWidthGeometry,text.resourceWidthHeight=value,geometry,height
  text.resourceWidth=text:GetStringWidth()or 0
 end
 return text.resourceWidth or 0
end
local function readoutSize(s)return s.fontSize*s.textScale/100 end
local readoutFlags={'','OUTLINE','THICKOUTLINE'}
local function timerStyle(s)
 local h=HUD.HorizontalTimers
 if h and h.TimerText then return h.TimerText(db,readoutSize(s),readoutFlags[s.outline])end
 return readoutSize(s),readoutFlags[s.outline]
end
local function snap(m,x)
 local h=HUD.HorizontalTimers
 return h and h.Snap and h.Snap(m.root,x)or x
end
function HUD.VisibleMeterReadout(m)
 local s=db[m.kind]
 return s.textEnabled and m.readoutValue and m.readoutValue~='' and HUD.VisibleResourceMeter(m)
end
function HUD.VisibleResourceMeter(m)
 if not db[m.kind].enabled or not m.visual:IsVisible()then return false end
 local alpha=m.visual.GetEffectiveAlpha and m.visual:GetEffectiveAlpha()or m.visual:GetAlpha()*m.root:GetAlpha()
 return alpha>.005
end
function HUD.ReadoutCrossSize(m,timer)
 local s=db[m.kind];local size=readoutSize(s)
 if not timer then
  if not HUD.VisibleMeterReadout(m)then return 0 end
  if m.geometry.horizontal then return HUD.ReadoutHeight(m,s)end
  return readoutWidth(m.text,m.geometry,m.spiritTextHeight)
 end
 local timerFlags
 size,timerFlags=timerStyle(s)
 if m.geometry.horizontal then return size end
 local sample=m.timerWidthSample
 if not sample then
  sample=m.root:CreateFontString();sample:Hide();m.timerWidthSample=sample
 end
 local path,flags=ReadoutFont(s),timerFlags
 if sample.size~=size or sample.path~=path or sample.flags~=flags then
  sample:SetFont(path,size,flags);sample:SetText('8.8')
  sample.width=sample.GetStringWidth and sample:GetStringWidth()or size*1.7
  sample.size,sample.path,sample.flags=size,path,flags
 end
 return sample.width
end
function HUD.MeterLabelOffset(m,size)
 local s=db[m.kind]
 if m.geometry.horizontal then return -s.textY+(size-readoutSize(s))/2 end
 return s.textX-2
end
function HUD.ReadoutHeight(m,s)
 local value=m.readoutValue
 if not value or value==''then return 0 end
 local size=m.spiritTextHeight or readoutSize(s)
 if m.measuredReadout~=value or m.measuredReadoutSize~=size then
  local _,breaks=value:gsub('\n','')
  local measured=m.text.GetStringHeight and m.text:GetStringHeight()or 0
  m.measuredReadoutHeight=math.max((breaks+1)*size,measured)
  m.measuredReadout,m.measuredReadoutSize=value,size
 end
 return m.measuredReadoutHeight
end
function HUD.PlaceMeterReadout(m,s)
 local anchor=m.segments[1].bar
 m.measuredReadout=nil
 m.text:ClearAllPoints()
 if m.geometry.horizontal then
  m.text:SetPoint('TOPRIGHT',anchor,'LEFT',snap(m,-8+s.textX),snap(m,s.textY+readoutSize(s)/2))
 else
  m.text:SetPoint('TOP',anchor,'BOTTOM',snap(m,-2+s.textX),snap(m,-2+s.textY))
 end
 if m.text.SetJustifyV then m.text:SetJustifyV('TOP');m.alertText:SetJustifyV('TOP')end
end
local function timerValue(text,decimal,value)
 if text.resourceTimerValue~=value or text.resourceTimerDecimal~=decimal then
  text:SetText(decimal and string.format('%.1f',value/10)or tostring(value))
  text.resourceTimerValue,text.resourceTimerDecimal=value,decimal
 end
end
function HUD.PlaceTimerReadout(text,m,parent,x,y,remaining,spaced)
 local geometry=m.geometry
 local s=db[m.kind]
 local size,flags,precision=timerStyle(s)
 local path=ReadoutFont(s)
 if text.resourceTimerFont~=path or text.resourceTimerSize~=size or text.resourceTimerFlags~=flags then
  text:SetFont(path,size,flags)
  text.resourceTimerFont,text.resourceTimerSize,text.resourceTimerFlags=path,size,flags
  text.resourceWidthValue,text.decimalMeasureGeometry=nil,nil
 end
 local whole=math.max(1,math.ceil(remaining-1e-6))
 local tenths=precision~=2 and (precision==3 or remaining<.95)and math.max(1,math.floor(remaining*10+.5))
 local span=(COUNT-1)*geometry.spacing/2+(m.segmentEndPadding or 0)
 local meterText=not spaced and HUD.VisibleMeterReadout(m)
 local point='TOP'
 if geometry.horizontal then
  point='TOPRIGHT';x=(spaced and x-3 or -span-8)+s.textX;y=y+s.textY+size/2
  if meterText then
   local height=HUD.ReadoutHeight(m,s)
   local top=-geometry.offset+s.textY+size/2
   if y<=top and y>top-height-3 then y=top-height-3
   elseif y>top and y<top+size+3 then y=top+size+3 end
  end
  timerValue(text,not not tenths,tenths or whole)
 else
  y=(spaced and y or -span)-2+s.textY
  if meterText then
   local width=readoutWidth(m.text,geometry,m.spiritTextHeight)
   if width>0 then
    local mainX=geometry.offset-2+(s.textX or 0)
    local scale=m.root.GetEffectiveScale and m.root:GetEffectiveScale()or m.root:GetScale()
    local gap=3/math.max(.1,scale)
    local room=2*(math.abs(x-mainX)-width/2-gap)
    if tenths then
     if text.decimalMeasureValue~=tenths or text.decimalMeasureGeometry~=geometry or text.decimalMeasureSize~=size then
      timerValue(text,true,tenths)
      text.decimalMeasure=readoutWidth(text,geometry,size)
      text.decimalMeasureValue,text.decimalMeasureGeometry,text.decimalMeasureSize=tenths,geometry,size
     end
    if precision~=3 and text.decimalMeasure>math.max(0,room)then tenths=nil end
    end
    timerValue(text,not not tenths,tenths or whole)
    local timerWidth=readoutWidth(text,geometry,size)
    if timerWidth>0 and room<timerWidth then
     if x<mainX then point='TOPRIGHT';x=mainX-width/2-gap
     else point='TOPLEFT';x=mainX+width/2+gap end
    end
   else timerValue(text,not not tenths,tenths or whole)end
  else timerValue(text,not not tenths,tenths or whole)
  end
 end
 x,y=snap(m,x),snap(m,y)
 if text.resourceAnchor==point and text.resourceAnchorX==x and text.resourceAnchorY==y then return end
 text.resourceAnchor,text.resourceAnchorX,text.resourceAnchorY=point,x,y
 text:ClearAllPoints();text:SetPoint(point,parent,'CENTER',x,y)
end
end
local function castReadout(m,now)
 local s=db[m.kind];local cast=m.cast;local text=cast.timeText
 local values=s.textEnabled
 if cast.timerKey and HUD.TimerLanes and HUD.TimerLanes.ValueWanted then values=HUD.TimerLanes.ValueWanted(cast.timerKey,values)end
 local shown=db.enabled and db.castEnabled and values and cast.gate:IsShown()and not FX.result
 local remaining
 if shown then
  if preview or unlocked then remaining=1.5
  elseif cast.active and cast.gate.resourceDuration then
   local duration=cast.gate.resourceDuration;remaining=math.max(0,duration.start+duration.length-now)
  end
 end
 if not remaining or remaining<=0 then if text and text:IsShown()then text:Hide()end;return end
 if not text then text=m.castLayer:CreateFontString(nil,'OVERLAY');cast.timeText=text;text:SetJustifyH('CENTER')end
 local color=not(preview or unlocked)and HUD.EffectiveCastColor()or HUD.CastBaseColor(true)
 if text.castR~=color[1]or text.castG~=color[2]or text.castB~=color[3]or text.castA~=(color[4]or 1)then
  text:SetTextColor(color[1],color[2],color[3],color[4]or 1);text.castR=color[1];text.castG=color[2];text.castB=color[3];text.castA=color[4]or 1
 end
 if text.castGeometry~=m.geometry or text.castBounds~=cast.bounds or text.castOffset~=cast.laneOffset then
  text.castX,text.castY=curvePosition(m,0)
  text.castGeometry=m.geometry;text.castBounds=cast.bounds;text.castOffset=cast.laneOffset
 end
 HUD.PlaceTimerReadout(text,m,m.root,text.castX,text.castY,remaining,HUD.TimerLanes and HUD.TimerLanes.enabled and cast.laneOffset~=nil)
 if not text:IsShown()then text:Show()end
end
function HUD.PaintCastAuraColor()
 if preview or unlocked or FX.result or castFlash then return end
 local color=HUD.EffectiveCastColor()
 for _,m in pairs(meters)do
  local cast=m.cast
  if cast.active and(cast.auraR~=color[1]or cast.auraG~=color[2]or cast.auraB~=color[3]or cast.auraA~=color[4])then
   cast.auraR,cast.auraG,cast.auraB,cast.auraA=color[1],color[2],color[3],color[4]
   for _,texture in ipairs(cast.textures)do texture:SetVertexColor(unpack(color))end
   castReadout(m,GetTime())
  end
 end
end
local originalRefreshCast=RefreshCast
local originalLayoutCast=LayoutCast
LayoutCast=function(m)
 m.cast.seamGuard=true
 m.cast.continuous=true;m.cast.track.continuous=true
 originalLayoutCast(m)
 for _,t in ipairs(m.cast.track.textures)do t:SetVertexColor(.12,.12,.12,(db.castBackgroundOpacity or 50)/100)end
 m.cast.endMarker:Hide()
end
RefreshCast=function(forceStop)
 -- Refresh the spell identity on cast events, never on every fill tick.
 if HUD.HorizontalTimers and HUD.ReadActiveCast then
  local name,_,_,channel=HUD.ReadActiveCast()
  HUD.castSpellName,HUD.castIsChannel=name,channel
 end
 originalRefreshCast(forceStop)
 for _,m in pairs(meters)do
  m.cast.auraR=nil
  -- Replace the flat white source spark, preserving its user's master toggle.
  m.cast.sparkClip:Hide()
  m.cast.endMarker:Hide()
  if forceStop or not m.cast.gate:IsShown()then local p=FX.pools[m];if p then p.host:Hide()end end
  castReadout(m,GetTime())
 end
end
ClearCastFlash=function()
 castFlash=nil;FX.result=nil
 for _,p in pairs(FX.pools)do p.host:Hide()end
end
FlashCastResult=function(interrupted,started)
 if not db or not db.enabled or not db.castEnabled or not db.castResultFlash or FX.result then return end
 local active=castPending;local f=1
 for _,m in pairs(meters)do if m.cast.active then active=true;f=fraction(m.cast.gate)end end
 if not active then return end -- no red flare for unrelated instant spell failures
 FX.result={started=started or GetTime(),duration=interrupted and .48 or .6,interrupted=not not interrupted,fraction=f}
 if HUD.TimerLanes and HUD.TimerLanes.HoldCastLayout then HUD.TimerLanes.HoldCastLayout(FX.result)end
 castFlash=interrupted and {1,.12,.06,1}or {1,.84,.35,1}
 -- Freeze the interrupted edge; discard its old numeric duration updater.
 for _,m in pairs(meters)do activeGates[m.cast.gate]=nil end
 RefreshCast()
 if wakeRuntime then wakeRuntime()end
end
-- Do not announce success 100ms before the real cast/channel endpoint.
ScheduleCastCompletion=function()
 castScheduleSerial=castScheduleSerial+1;local serial=castScheduleSerial
 local duration=UnitCastingDuration('player')or UnitChannelDuration('player')
 if not duration or not castPending then return end
 local ending=duration:GetEndTime();FX.expectedEnd=ending
 after(math.max(0,ending-GetTime()),function()
  if serial~=castScheduleSerial or not castPending then return end
  FlashCastResult(false,ending);castPending=false
 end)
end
function FX.HandleEvent(event)
 if event=='UNIT_SPELLCAST_STOP'or event=='UNIT_SPELLCAST_CHANNEL_STOP'then
  if castPending and not FX.result and FX.expectedEnd then
   if GetTime()<FX.expectedEnd-.03 then FlashCastResult(true)
   elseif event=='UNIT_SPELLCAST_CHANNEL_STOP'then FlashCastResult(false)end
   if FX.result then castPending=false;castScheduleSerial=castScheduleSerial+1 end
  end
 end
end
function FX.Tick(now)
 local result=FX.result;local age=result and now-result.started or 0
 if result and (age>=result.duration or not db.enabled or not db.castEnabled or not db.castResultFlash)then
  ClearCastFlash();RefreshCast();result=nil
 end
 local alive=false
 for _,m in pairs(meters)do
  castReadout(m,now)
  local visible=db.enabled and db.castEnabled and m.cast.gate:IsShown()
  local spark=db.castSpark
  if HUD.HorizontalTimers and HUD.HorizontalTimers.ResourceSpark then spark=HUD.HorizontalTimers.ResourceSpark(db)end
  local moving=visible and (m.cast.active or preview or unlocked)and spark
  if result and visible or moving then
   local p=pool(m);p.host:Show()
   for _,t in ipairs(p.burst)do if t:IsShown()then t:Hide()end end
   if result then
    alive=true;local phase=clamp(age/result.duration)
    local fade=(1-phase)^1.8;local burst=math.sin(math.pi*math.min(1,phase*2.5))
    local f=result.interrupted and result.fraction*(1-.12*phase)or 1
    m.cast.gate:SetMinMaxValues(0,1);m.cast.gate:SetValue(f)
    local r,g,b=1,result.interrupted and .12 or .76+.24*math.exp(-age*14),result.interrupted and .04 or .22+.78*math.exp(-age*14)
    for _,t in ipairs(m.cast.textures)do t:SetVertexColor(r,g,b,fade)end
    m.cast.track.gate:SetAlpha(fade);m.cast.endMarker:SetAlpha(fade)
    -- A row of separated glow sprites reads as dashes during the completion
    -- fade. Success uses the continuous gold-white ribbon and endpoint bloom;
    -- only interruption scatters individual red fragments.
    if result.interrupted then for i,t in ipairs(p.burst)do
     local at=(i-1)/17*f;local spread=phase*10
     place(t,m,at,db.castWidth*(2.6+burst*1.8),r,g,b,fade*(.2+burst*.3),spread*math.sin(i*2.4),spread*math.cos(i*2.4))
    end end
    if result.interrupted then hideComet(p)
    else comet(m,p,1,fade*(1+burst*.3))end
   else
    m.cast.track.gate:SetAlpha(1);m.cast.endMarker:SetAlpha((db.castEndOpacity or 95)/100)
    comet(m,p,fraction(m.cast.gate),1);alive=alive or m.cast.active
   end
  else
   local p=FX.pools[m];if p then p.host:Hide()end
   m.cast.track.gate:SetAlpha(1)
  end
 end
 return alive
end
