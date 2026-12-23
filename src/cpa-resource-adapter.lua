-- Scoped compatibility for the recovered CPA ResourceHUD, original 3.3.5 only.
-- The source module follows below; no global frame/API shims are installed.
local E=EpochModsStormscion
local resourceKinds={'health','mana'}
if not E then return end
E.CPA=E.CPA or {};E.CPA.schemas=E.CPA.schemas or {}
local nativeCreateFrame=CreateFrame
local nativeUnitCastingInfo, nativeUnitChannelInfo=UnitCastingInfo,UnitChannelInfo
local nativeGetSpellInfo=GetSpellInfo
local nativeUnitPower,nativeUnitPowerMax,nativeUnitPowerType=UnitPower,UnitPowerMax,UnitPowerType
local resourceIsDruid=UnitClass and select(2,UnitClass('player'))=='DRUID'
local selectedPowerType=0
local queue,activeGates,containers,pulses={},{},{},{}
local runtime=nativeCreateFrame('Frame')
local wakeRuntime
local laneMode=false
local DrawRibbonStroke
local function after(delay,fn)queue[#queue+1]={GetTime()+delay,fn};if wakeRuntime then wakeRuntime()end end
local C_Timer={After=after}
local shown=E.ClientCompat.SetShown
local curveMethods={}
function curveMethods:SetType(t)self.kind=t end
function curveMethods:AddPoint(x,y)self.points[#self.points+1]={x,y}end
function curveMethods:Evaluate(x)
 local p=self.points[1]
 for i=2,#self.points do local n=self.points[i];if x<n[1]then
  if self.kind==2 then return p[2]end
  return p[2]+(n[2]-p[2])*(x-p[1])/(n[1]-p[1])
 end;p=n end
 return p and p[2]or x
end
local curveMeta={__index=curveMethods}
local function curve()return setmetatable({points={}},curveMeta)end
local C_CurveUtil={CreateCurve=curve}
local Enum={LuaCurveType={Linear=1,Step=2}}
local CurveConstants={ScaleTo100={scale=true}}
local function ratio(value,maximum,c)
 local v=maximum and maximum>0 and math.max(0,math.min(1,(value or 0)/maximum))or 0
 if c==CurveConstants.ScaleTo100 then return v*100+1e-9 end
 return c and c:Evaluate(v)or v
end
local function UnitHealthPercent(_,_,c)return ratio(UnitHealth('player'),UnitHealthMax('player'),c)end
local function casterMana()return resourceIsDruid and nativeUnitPower and nativeUnitPower('player',0)or UnitMana('player')end
local function resourcePower()return nativeUnitPower and nativeUnitPower('player',selectedPowerType)or UnitMana('player')end
local function resourcePowerMax()return nativeUnitPowerMax and nativeUnitPowerMax('player',selectedPowerType)or UnitManaMax('player')end
local function UnitPowerPercent(_,_,_,c)return ratio(resourcePower(),resourcePowerMax(),c)end
local function UnitPower()return resourcePower()end
local function AbbreviateNumbers(v)
 if v>=1000 then return string.format('%.1fk',v/1000)end
 return tostring(math.floor(v))
end
local C_DurationUtil={}
local durationMethods={}
function durationMethods:SetTimeFromStart(start,length)self.start=start;self.length=length end
function durationMethods:HasSecretValues()return false end
function durationMethods:GetEndTime()return self.start+self.length end
local durationMeta={__index=durationMethods}
function C_DurationUtil.CreateDuration()return setmetatable({},durationMeta)end
local function castDuration(api)
 if not api then return end
 local name,_,_,_,startMS,endMS=api('player')
 if name and type(startMS)=='number'and type(endMS)=='number'and endMS>startMS then
  local d=C_DurationUtil.CreateDuration();d:SetTimeFromStart(startMS/1000,(endMS-startMS)/1000);return d
 end
end
local function UnitCastingDuration()return castDuration(nativeUnitCastingInfo)end
local function UnitChannelDuration()return castDuration(nativeUnitChannelInfo)end
local function CostsMana(name,rank,id)
 local auras=E.PlayerAuras
 if auras and auras.CostsMana then return auras.CostsMana(name,rank,id)end
 if type(name)~='string' and type(name)~='number'then return false end
 local _,_,_,cost,_,power=nativeGetSpellInfo(name,rank)
 return power==0 and type(cost)=='number' and cost>0
end
local issecretvalue=function()return false end
-- Preserve a rotated non-square segment's aspect ratio, using inverse UVs.
-- The source TGA edges are transparent, so clipping needs no modern masks.
local function segmentUV(c,s,width,height,x,y)
 return .5+(c*x+s*y)/width,.5-(-s*x+c*y)/height
end
local function drawSegmentSlice(bar,t,from,to)
 if to<=from then
  t.resourceSliceSignature=nil
  if t:IsShown()then
   if E.CountSample then E.CountSample('resourceBands')end
   t:Hide()
  end
  return
 end
 local width,height=bar:GetWidth(),bar:GetHeight()
 local reverse=bar.resourceReverse
 local horizontal=bar.resourceOrientation=='HORIZONTAL'
 local left,right,bottom,top=-width/2,width/2,-height/2,height/2
 if horizontal then
  if reverse then left,right=right-width*to,right-width*from else left,right=left+width*from,left+width*to end
 else
  if reverse then bottom,top=top-height*to,top-height*from else bottom,top=bottom+height*from,bottom+height*to end
 end
 local original=bar.resourceTexture
 local angle=original.resourceAngle or 0
 local generation=original.resourceGeneration or 0
 local cache=t.resourceSliceCache
 if t.resourceSliceSignature and cache and cache[1]==from and cache[2]==to and cache[3]==width and cache[4]==height and cache[5]==angle and cache[6]==horizontal and cache[7]==reverse and cache[8]==generation then return end
 cache=cache or {};t.resourceSliceCache=cache;t.resourceSliceSignature=true
 cache[1],cache[2],cache[3],cache[4]=from,to,width,height
 cache[5],cache[6],cache[7],cache[8]=angle,horizontal,reverse,generation
 if E.CountSample then E.CountSample('resourceBands')end
 local c,s=math.cos(angle),math.sin(angle)
 local cx,cy=(left+right)/2,(bottom+top)/2
 local dx,dy=c*cx-s*cy,s*cx+c*cy
 local w=math.abs(c)*(right-left)+math.abs(s)*(top-bottom)
 local h=math.abs(s)*(right-left)+math.abs(c)*(top-bottom)
 local a,b=segmentUV(c,s,width,height,dx-w/2,dy+h/2);local d,e=segmentUV(c,s,width,height,dx-w/2,dy-h/2)
 local g,k=segmentUV(c,s,width,height,dx+w/2,dy+h/2);local i,j=segmentUV(c,s,width,height,dx+w/2,dy-h/2)
 t:ClearAllPoints();t:SetPoint('CENTER',bar,'CENTER',dx,dy);t:SetWidth(w);t:SetHeight(h)
 t:SetTexCoord(a,b,d,e,g,k,i,j);t:Show()
end
local function drawSegment(bar)
 local t=bar.resourceTexture;if not t then return end
 local lo,hi=bar:GetMinMaxValues()
 local f=math.max(0,math.min(1,((bar.resourceValue or 0)-lo)/math.max(.00001,hi-lo)))
 if bar.resourceVisualFraction~=nil then f=bar.resourceVisualFraction end
 local change=bar.resourceTransition
 if not change or not change.tint or f<=0 then
  local trail=bar.resourceTransitionTexture
  if trail then
   if trail:IsShown()then trail:Hide()end
   trail.resourceSliceSignature=nil
  end
  drawSegmentSlice(bar,t,0,f);return
 end
 local boundary=math.min(f,change.baseBoundary)
 -- Two adjacent slices replace the original fill. They never add a glow layer
 -- over it, and both inherit the same segment and meter opacity.
 drawSegmentSlice(bar,t,0,boundary)
 local trail=bar.resourceTransitionTexture
 if not trail then trail=bar:CreateTexture(nil,'ARTWORK');trail:SetBlendMode('BLEND');bar.resourceTransitionTexture=trail end
 local path=t:GetTexture()
 if trail.resourcePath~=path then trail:SetTexture(path);trail.resourcePath=path;trail.resourceSliceSignature=nil end
 local r,g,b,alpha=bar:GetStatusBarColor();alpha=alpha or 1
 local mix=change.tintMix or 0;local color=change.tint
 trail:SetVertexColor(r+(color[1]-r)*mix,g+(color[2]-g)*mix,b+(color[3]-b)*mix,alpha)
 trail:SetAlpha(t:GetAlpha())
 drawSegmentSlice(bar,trail,boundary,f)
end
local function textureRotation(t,angle)
 t.resourceAngle=angle
 if t.resourceBar then drawSegment(t.resourceBar);return end
 local c,s=math.cos(angle),math.sin(angle)
 local width,height=t:GetWidth(),t:GetHeight()
 if width<=0 or height<=0 then return end
 local w=math.abs(c)*width+math.abs(s)*height
 local h=math.abs(s)*width+math.abs(c)*height
 local a,b=segmentUV(c,s,width,height,-w/2,h/2);local d,e=segmentUV(c,s,width,height,-w/2,-h/2)
 local g,k=segmentUV(c,s,width,height,w/2,h/2);local i,j=segmentUV(c,s,width,height,w/2,-h/2)
 t:SetWidth(w);t:SetHeight(h)
 t:SetTexCoord(a,b,d,e,g,k,i,j)
end
local function legacyTexture(self,path,...)
 if type(path)=='string'then
  local a,b=...
  return self.resourceNativeSetTexture(self,path,a==true or a=='REPEAT',b==true or b=='REPEAT')
 end
 return self.resourceNativeSetTexture(self,path,...)
end
local function colorTexture(self,...)self:SetTexture(...)end
local function decorateTexture(t)
 t.resourceNativeSetTexture=t.SetTexture;t.SetTexture=legacyTexture
 if not t.SetColorTexture then t.SetColorTexture=colorTexture end
 t.SetRotation=textureRotation
 if not t.SetShown then t.SetShown=shown end
 return t
end
local function createLegacyTexture(self,...)
 return decorateTexture(self.resourceNativeCreateTexture(self,...))
end
local function setResourceEnabled(self,v)self.resourceEnabled=v end
local function registerLegacyUnitEvent(self,event)self:RegisterEvent(event)end
local function scanContainer(f)
 if laneMode then return end
 if not f.resourceEnabled or not f.resourceSlots then return end
 for _,slot in ipairs(f.resourceSlots)do
  if E.CountSample then E.CountSample('resourceAuraScans')end
  local found,foundDuration,foundExpiration
  for index=1,40 do
   local name,_,_,_,_,duration,expiration,_,_,_,id=UnitBuff(f.resourceUnit or'player',index)
   if not name then break end
   if slot.ids[id]or slot.names[name]then found=true;foundDuration=duration;foundExpiration=expiration;break end
  end
  local b=slot.button
  b:SetShown(not not found)
  if b.resourceIndicator then b.resourceIndicator:SetShown(not not found)end
  if b.resourceDurationGate then
   local gate=b.resourceDurationGate
   if found and foundDuration and foundDuration>0 then
    local duration=slot.duration or {};slot.duration=duration
    duration.start=foundExpiration-foundDuration;duration.length=foundDuration;gate.resourceDuration=duration
    if not activeGates[gate]then gate:SetMinMaxValues(0,1)end
    gate.resourceDirection=1;activeGates[gate]=true;gate:Show()
   else activeGates[gate]=nil;gate.resourceDuration=nil;gate:SetValue(0);gate:Hide()end
  end
 end
end
local function CreateFrame(kind,name,parent,template)
 if template=='BackdropTemplate'or template=='CustomAuraContainerTemplate'then template=nil end
 local f=nativeCreateFrame(kind=='AuraContainer'and'Frame'or kind,name,parent,template)
 local nativeTexture=f.CreateTexture
 if nativeTexture then f.resourceNativeCreateTexture=nativeTexture;f.CreateTexture=createLegacyTexture end
 if not f.SetShown then f.SetShown=shown end
 if not f.SetEnabled then f.SetEnabled=setResourceEnabled end
 if not f.RegisterUnitEvent then f.RegisterUnitEvent=registerLegacyUnitEvent end
 if kind=='StatusBar'then
  local originalValue,originalTexture,originalColor,originalGetter=f.SetValue,f.SetStatusBarTexture,f.SetStatusBarColor,f.GetStatusBarTexture
  local originalMinMax=f.SetMinMaxValues
  f.SetMinMaxValues=function(self,low,high)
   if self.resourceNativeLow==low and self.resourceNativeHigh==high then return end
   self.resourceNativeLow,self.resourceNativeHigh=low,high
   self.resourceNativeValueDirty=true
   originalMinMax(self,low,high)
  end
  f.SetOrientation=function(self,v)self.resourceOrientation=v end
  f.SetReverseFill=function(self,v)self.resourceReverse=v end
  f.SetStatusBarTexture=function(self,path)
   if not self.resourceNativeTexture then
    originalTexture(self,[[Interface\Buttons\WHITE8X8]])
    self.resourceNativeTexture=originalGetter(self)
   end
   -- Native status bars manage their fill's alpha/visibility internally. An
   -- alpha-only hide can reappear after updates as a solid colored rectangle.
   -- Remove the native artwork entirely; our cropped pill is the sole fill.
   self.resourceNativeTexture:SetTexture(nil);self.resourceNativeTexture:SetAlpha(0);self.resourceNativeTexture:Hide()
   local t=self.resourceTexture or self:CreateTexture(nil,'ARTWORK')
   self.resourceTexture=t;t.resourceBar=self;t.resourceGeneration=(t.resourceGeneration or 0)+1;t:SetTexture(path)
   self.GetStatusBarTexture=function(o)return o.resourceTexture end
   drawSegment(self)
  end
  f.SetValue=function(self,v)
   if self.resourceValue~=v or self.resourceNativeValueDirty then
    self.resourceValue=v;self.resourceNativeValueDirty=nil;originalValue(self,v)
   end
   drawSegment(self)
   -- Crop ribbons synchronously, before their gate can become visible. Waiting
   -- for the shared OnUpdate exposes stale/full art on the first idle cast.
   if DrawRibbonStroke and self.resourceStrokes then for _,stroke in ipairs(self.resourceStrokes)do DrawRibbonStroke(stroke)end end
  end
  f.SetStatusBarColor=function(self,...)originalColor(self,...);if self.resourceTexture then self.resourceTexture:SetVertexColor(...)end end
  f.SetTimerDuration=function(self,duration,_,direction)
   self.resourceDuration=duration;self.resourceDirection=direction;activeGates[self]=true
   local progress=math.max(0,math.min(1,(GetTime()-duration.start)/math.max(.00001,duration.length)))
   self:SetMinMaxValues(0,1);self:SetValue(direction==1 and 1-progress or progress)
   if wakeRuntime then wakeRuntime()end
  end
 elseif kind=='AuraContainer'then
  f.resourceSlots={};containers[f]=true
  f.SetUnit=function(self,unit)self.resourceUnit=unit end
  f.SetEnabled=function(self,v)
   self.resourceEnabled=v
   if v then scanContainer(self)else
    for _,slot in ipairs(self.resourceSlots)do slot.button:Hide();if slot.button.resourceIndicator then slot.button.resourceIndicator:Hide()end end
   end
  end
  f.AddAuraSlot=function(self,key,filter,config)
   local b=CreateFrame('Frame',nil,self)
   b.SetDurationBar=function(button,gate)button.resourceDurationGate=gate;scanContainer(self)end
   b.AddDispelTypeTexture=function(button,t)button.resourceIndicator=t;scanContainer(self)end
   local slot={ids=config.candidateFilters.includeSpellIDs,names={},button=b}
   for id in pairs(slot.ids)do local spell=nativeGetSpellInfo(id);if spell then slot.names[spell]=true end end
   self.resourceSlots[#self.resourceSlots+1]=slot
   config.initializeFrame(b)
   scanContainer(self)
  end
 end
 return f
end
local function alphaAnimation(frame)
 local group={playing=false,minimum=.65}
 function group:Play()
  if E.ReducedMotion and E.ReducedMotion()then return end
  self.playing=true;self.started=GetTime();pulses[frame]=self
  if wakeRuntime then wakeRuntime()end
 end
 function group:Stop()self.playing=false;pulses[frame]=nil end
 function group:IsPlaying()return self.playing end
 function group:SetMinimum(v)self.minimum=v end
 return group
end
local function ribbonUV(q,x,y)
 local vx,vy=x-q.x1+q.nx,y-q.y1+q.ny
 local det=2*q.nx*q.dy-2*q.ny*q.dx
 return (vx*q.dy-vy*q.dx)/det,1-(2*q.nx*vy-2*q.ny*vx)/det
end
-- Joined meter quads are ordered along the fill axis. Between two values
-- only the quads touched by the moving edge can change.
local function meterBandRange(textures,horizontal,low,high)
 local first,last=1,#textures
 while first<last do
  local mid=math.floor((first+last)/2);local q=textures[mid].resourceQuad
  if (horizontal and q.right or q.top)<=low then first=mid+1 else last=mid end
 end
 local left,right=first,#textures
 while left<right do
  local mid=math.ceil((left+right)/2);local q=textures[mid].resourceQuad
  if (horizontal and q.left or q.bottom)>=high then right=mid-1 else left=mid end
 end
 return first,left
end
-- Meter caps reach past the end pill centers. Continue the endpoint tangents
-- across that padding on the existing pixel-snapped mesh. Its axial bounds and
-- cross-section widths stay fixed, so fill clipping and band lookup still agree.
local function extendMeterEnds(stroke,g)
 g.meterEndsExtended=true
 local tangent=stroke.meterTangent
 if stroke.meterPadding==0 or tangent==0 then return end
 local horizontal,halfSpan=g.horizontal,stroke.meterHalfSpan
 local originalLow,originalHigh=horizontal and g.bottom or g.left,horizontal and g.top or g.right
 local crossLow,crossHigh=originalLow,originalHigh
 for _,texture in ipairs(stroke.textures)do
  local q=texture.resourceQuad
  if not q.empty then
   local first,last=q.y1,q.y1+q.dy
   if horizontal then first,last=q.x1,q.x1+q.dx end
   local a=math.min(0,halfSpan-math.abs(first))*tangent
   local b=math.min(0,halfSpan-math.abs(last))*tangent
   if a~=0 or b~=0 then
    if horizontal then
     q.y1,q.dy=q.y1-a,q.dy+a-b
     local y2=q.y1+q.dy
     q.bottom,q.top=math.min(q.y1,y2)-q.ny,math.max(q.y1,y2)+q.ny
     crossLow,crossHigh=math.min(crossLow,q.bottom),math.max(crossHigh,q.top)
    else
     q.x1,q.dx=q.x1+a,q.dx+b-a
     local x2=q.x1+q.dx
     q.left,q.right=math.min(q.x1,x2)-q.nx,math.max(q.x1,x2)+q.nx
     crossLow,crossHigh=math.min(crossLow,q.left),math.max(crossHigh,q.right)
    end
   end
  end
 end
 if crossLow==originalLow and crossHigh==originalHigh then return end
 if horizontal then g.bottom,g.top=crossLow,crossHigh else g.left,g.right=crossLow,crossHigh end
 local gate=stroke.gate
 gate:ClearAllPoints()
 gate:SetPoint('CENTER',stroke.root,'CENTER',(g.left+g.right)/2,(g.bottom+g.top)/2)
 gate:SetSize(g.right-g.left,g.top-g.bottom)
end
DrawRibbonStroke=function(stroke)
 local gate=stroke.gate
 local g=stroke.bounds
 if not g then return end
 if stroke.meterTangent and not g.meterEndsExtended then extendMeterEnds(stroke,g)end
 local lo,hi=gate:GetMinMaxValues()
 local f=math.max(0,math.min(1,((gate.resourceValue or 0)-lo)/math.max(.00001,hi-lo)))
 local from=stroke.lowerFraction or 0
 if stroke.lastFraction==f and stroke.lastFrom==from and stroke.lastBounds==g and stroke.lastReverse==gate.resourceReverse and stroke.lastSparkSize==stroke.sparkSize then return end
 local previous=stroke.lastBounds==g and stroke.lastReverse==gate.resourceReverse and stroke.lastFraction
 local previousFrom=stroke.lastFrom
 stroke.lastFrom=from
 stroke.lastFraction=f;stroke.lastBounds=g;stroke.lastReverse=gate.resourceReverse;stroke.lastSparkSize=stroke.sparkSize
 local low,high=g.horizontal and g.left or g.bottom,g.horizontal and g.right or g.top
 local a,b=low+(high-low)*from,low+(high-low)*f
 if gate.resourceReverse then a,b=high-(high-low)*f,high-(high-low)*from end
 if stroke.spark then
  local pos=low+(high-low)*f
  local size=stroke.sparkSize or 8;a,b=pos-size/2,pos+size/2
 end
 local bleed=0
 if stroke.seamGuard and not stroke.continuousJoins then
  local scale=stroke.root.GetEffectiveScale and stroke.root:GetEffectiveScale()or stroke.root:GetScale()
  bleed=.25/math.max(.01,scale)
 end
 local textures=stroke.textures
 local first,last=1,#textures
 if previous and previousFrom and stroke.continuousJoins and stroke.meterOffset~=nil and not stroke.spark
  and (previousFrom==from or previous==f)then
  -- During heal handoff the lower edge moves while the upper edge stays
  -- fixed. Limit that redraw to the swept bands just like the normal fill.
  local lower=previousFrom~=from
  local old=lower and previousFrom or previous
  local edge=gate.resourceReverse and high-(high-low)*old or low+(high-low)*old
  local target=lower and a or b
  if gate.resourceReverse then target=lower and b or a end
  first,last=meterBandRange(textures,g.horizontal,math.min(edge,target),math.max(edge,target))
 end
 for i=first,last do
  local t=textures[i]
  local q=t.resourceQuad
  if q and not q.empty then
   local l,r,bt,tp=q.left,q.right,q.bottom,q.top
   if stroke.seamGuard and not stroke.continuousJoins then
    -- Adjacent subpixel strips can rasterize to different pixel rows on 335.
    -- Overlap their internal joins slightly, never the global fill/cap edge.
    if g.horizontal then l=math.max(low,l-bleed);r=math.min(high,r+bleed)
    else bt=math.max(low,bt-bleed);tp=math.min(high,tp+bleed)end
   end
   if g.horizontal then l=math.max(l,a);r=math.min(r,b)else bt=math.max(bt,a);tp=math.min(tp,b)end
   if l<r and bt<tp and (f>0 or stroke.spark)then
    -- Fully filled quads stay fixed: only redraw the moving clipped edge.
    local changed=t.resourceDrawQuad~=q or t.resourceDrawLeft~=l or t.resourceDrawRight~=r or t.resourceDrawBottom~=bt or t.resourceDrawTop~=tp
    if E.CountSample and (changed or not t:IsShown())then E.CountSample('resourceBands')end
    if changed then
     local aa,bb=ribbonUV(q,l,tp);local c,d=ribbonUV(q,l,bt);local e,ff=ribbonUV(q,r,tp);local h,i=ribbonUV(q,r,bt)
     if stroke.seamGuard then
      -- TimerLine has identical axial rows; sample inside its 8px canvas so
      -- fractional joins never sample the texture's wrap/clamp boundary.
      bb=math.max(.0625,math.min(.9375,bb));d=math.max(.0625,math.min(.9375,d))
      ff=math.max(.0625,math.min(.9375,ff));i=math.max(.0625,math.min(.9375,i))
     end
     t:ClearAllPoints();t:SetPoint('BOTTOMLEFT',stroke.root,'CENTER',l,bt)
     t:SetWidth(r-l);t:SetHeight(tp-bt);t:SetTexCoord(aa,bb,c,d,e,ff,h,i)
     t.resourceDrawQuad=q;t.resourceDrawLeft=l;t.resourceDrawRight=r;t.resourceDrawBottom=bt;t.resourceDrawTop=tp
    end
    if not t:IsShown()then t:Show()end
   elseif t:IsShown()then
    if E.CountSample then E.CountSample('resourceBands')end
    t:Hide()
   end
  elseif t:IsShown()then
   if E.CountSample then E.CountSample('resourceBands')end
   t:Hide()
  end
 end
end
-- Static timing overlays share the fill's mesh and feathered cross-width mask.
-- Uniform opacity meets at every join; no thin rotated crossbar/end crop.
local function drawRibbonBand(stroke,band,from,to,reverse,opacity)
 local g=stroke.bounds;if not g then return end
 if band.bounds==g and band.from==from and band.to==to and band.reverse==reverse and band.opacity==opacity then return end
 band.bounds,band.from,band.to,band.reverse,band.opacity=g,from,to,reverse,opacity
 local low,high=g.horizontal and g.left or g.bottom,g.horizontal and g.right or g.top
 local a,b=low+(high-low)*from,low+(high-low)*to
 local count=0
 for _,source in ipairs(stroke.textures)do local q=source.resourceQuad
  if q and not q.empty then
   local l,r,bt,tp=q.left,q.right,q.bottom,q.top
   if g.horizontal then l=math.max(l,a);r=math.min(r,b)else bt=math.max(bt,a);tp=math.min(tp,b)end
   if l<r and bt<tp then
    count=count+1;local t=band.textures[count]
    if not t then
     t=band.host:CreateTexture(nil,'OVERLAY');band.textures[count]=t
     t:SetTexture('Interface\\AddOns\\EpochModsStormscion\\Media\\ResourceHUD\\TimerLine.tga');t:SetBlendMode('BLEND')
    end
    local aa,bb=ribbonUV(q,l,tp);local c,d=ribbonUV(q,l,bt);local e,f=ribbonUV(q,r,tp);local h,i=ribbonUV(q,r,bt)
    bb=math.max(.0625,math.min(.9375,bb));d=math.max(.0625,math.min(.9375,d))
    f=math.max(.0625,math.min(.9375,f));i=math.max(.0625,math.min(.9375,i))
    t:ClearAllPoints();t:SetPoint('BOTTOMLEFT',stroke.root,'CENTER',l,bt);t:SetSize(r-l,tp-bt);t:SetTexCoord(aa,bb,c,d,e,f,h,i)
    t:SetVertexColor(1,.94,.76,opacity)
    if E.CountSample then E.CountSample('resourceBands')end
    t.resourceDrawLeft,t.resourceDrawRight,t.resourceDrawBottom,t.resourceDrawTop=l,r,bt,tp
    t.bandAlphaStart,t.bandAlphaEnd=opacity,opacity
    if not t:IsShown()then t:Show()end
   end
  end
 end
 for n=count+1,band.count or 0 do local t=band.textures[n];if t:IsShown()then
  if E.CountSample then E.CountSample('resourceBands')end
  t:Hide()
 end end
 band.count=count
end
-- Locate the visible cap in the same polyline that the fill actually draws.
-- Analytic curve evaluation and a separate width-dependent bounds mapping can
-- disagree with the rendered strip; this also avoids eleven trig calls/point.
local function ribbonEdgeIntersection(at,x1,y1,x2,y2,min,max)
 if y1~=y2 and at>=math.min(y1,y2)-.0000001 and at<=math.max(y1,y2)+.0000001 then
  local x=x1+(x2-x1)*(at-y1)/(y2-y1);return math.min(min,x),math.max(max,x)
 end
 return min,max
end
local function ribbonEdgePoint(stroke,f)
 local g=stroke.bounds;local ts=stroke.textures
 if not g or #ts==0 then return end
 local horizontal=g.horizontal
 local low,high=horizontal and g.left or g.bottom,horizontal and g.right or g.top
 local at=low+(high-low)*math.max(0,math.min(1,f))
 local first,last=1,#ts
 while first<last do
  local mid=math.floor((first+last)/2);local q=ts[mid].resourceQuad
  if(horizontal and q.right or q.top)<at then first=mid+1 else last=mid end
 end
 local q=ts[first].resourceQuad
 while q and q.empty and first<#ts do first=first+1;q=ts[first].resourceQuad end
 if not q or q.empty then return end
 if stroke.laneOffset~=nil or stroke.manaLane then
  local a,d=horizontal and q.x1 or q.y1,horizontal and q.dx or q.dy
  local t=math.max(0,math.min(1,(at-a)/d))
  return q.x1+q.dx*t,q.y1+q.dy*t
 end
 -- Legacy normal-width ribbons have slanted end caps. Intersect the visible
 -- cap with their four real edges, without constructing temporary vertices.
 local a1,b1=q.x1-q.nx,q.y1-q.ny
 local a2,b2=a1+q.dx,b1+q.dy
 local a3,b3=q.x1+q.dx+q.nx,q.y1+q.dy+q.ny
 local a4,b4=q.x1+q.nx,q.y1+q.ny
 if horizontal then a1,b1,a2,b2,a3,b3,a4,b4=b1,a1,b2,a2,b3,a3,b4,a4 end
 local min,max=math.huge,-math.huge
 min,max=ribbonEdgeIntersection(at,a1,b1,a2,b2,min,max)
 min,max=ribbonEdgeIntersection(at,a2,b2,a3,b3,min,max)
 min,max=ribbonEdgeIntersection(at,a3,b3,a4,b4,min,max)
 min,max=ribbonEdgeIntersection(at,a4,b4,a1,b1,min,max)
 if min<=max then if horizontal then return at,(min+max)/2 else return(min+max)/2,at end end
 return q.x1,q.y1
end
-- Intersect a local cross-section with the rendered ribbon's two edge paths.
-- Equal axis-aligned offsets would ignore the curve's slope; use its tangent
-- and the actual mesh boundaries, including neighboring pieces at wide bars.
local function sectionIntersection(x,y,nx,ny,ax,ay,dx,dy,negative,positive)
 local det=nx*dy-ny*dx;if math.abs(det)<1e-9 then return negative,positive end
 local vx,vy=ax-x,ay-y;local t=(vx*ny-vy*nx)/det
 if t< -1e-7 or t>1+1e-7 then return negative,positive end
 local s=(vx*dy-vy*dx)/det
 if s<=1e-7 and s>negative then negative=s end
 if s>=-1e-7 and s<positive then positive=s end
 return negative,positive
end
local function ribbonCrossSection(stroke,f,thickness)
 local bounds=stroke.bounds;if not bounds then return end
 local x,y=ribbonEdgePoint(stroke,f);if not x then return end
 local horizontal=bounds.horizontal;local at=horizontal and x or y
 local chosen,first,last
 for _,texture in ipairs(stroke.textures)do local q=texture.resourceQuad
  if q and not q.empty then
   first=first or q;last=q
   local a=horizontal and q.x1 or q.y1;local d=horizontal and q.dx or q.dy
   if not chosen and at>=a-1e-7 and at<=a+d+1e-7 then chosen=q end
  end
 end
 local q=chosen or first;if not q then return end
 local length=math.sqrt(q.dx*q.dx+q.dy*q.dy);if length<1e-9 then return end
 local tx,ty=q.dx/length,q.dy/length;local nx,ny=ty,-tx
 -- At the endpoints keep the thin band inside the longitudinal limits.
 local along=horizontal and tx or ty
 if math.abs(along)>1e-9 then
  local low,high=horizontal and bounds.left or bounds.bottom,horizontal and bounds.right or bounds.top
  local inset=math.min((thickness or 0)*.5*math.abs(along),(high-low)*.5)
  local wanted=math.max(low+inset,math.min(high-inset,at));local move=(wanted-at)/along
  x,y=x+tx*move,y+ty*move
 end
 local negative,positive=-math.huge,math.huge
 for _,texture in ipairs(stroke.textures)do local edge=texture.resourceQuad
  if edge and not edge.empty then
   negative,positive=sectionIntersection(x,y,nx,ny,edge.x1-edge.nx,edge.y1-edge.ny,edge.dx,edge.dy,negative,positive)
   negative,positive=sectionIntersection(x,y,nx,ny,edge.x1+edge.nx,edge.y1+edge.ny,edge.dx,edge.dy,negative,positive)
  end
 end
 negative,positive=sectionIntersection(x,y,nx,ny,first.x1-first.nx,first.y1-first.ny,2*first.nx,2*first.ny,negative,positive)
 negative,positive=sectionIntersection(x,y,nx,ny,last.x1+last.dx-last.nx,last.y1+last.dy-last.ny,2*last.nx,2*last.ny,negative,positive)
 if negative==-math.huge or positive==math.huge or positive-negative<1e-7 then return end
 return x+negative*nx,y+negative*ny,x+positive*nx,y+positive*ny,tx,ty
end
-- Wide curves can intersect different mesh pieces on either edge; use their
-- actual midpoint rather than assuming equal offsets from one centerline.
local function ribbonSparkPoint(stroke,f)
 if stroke.sparkBounds==stroke.bounds and stroke.sparkFraction==f then return stroke.sparkX,stroke.sparkY end
 local x,y=ribbonEdgePoint(stroke,f)
 local bounds=stroke.bounds;local textures=stroke.textures
 if x and stroke.laneOffset~=nil and f>0 and f<1 then
  local horizontal=bounds.horizontal;local at=horizontal and x or y
  local low,high=1,#textures
  while low<high do
   local mid=math.floor((low+high)/2);local q=textures[mid].resourceQuad
   if(horizontal and q.x1+q.dx or q.y1+q.dy)<at-1e-7 then low=mid+1 else high=mid end
  end
  local index=low;local q=textures[index].resourceQuad
  while q.empty and index<#textures do index=index+1;q=textures[index].resourceQuad end
  local length=math.sqrt(q.dx*q.dx+q.dy*q.dy)
  if length>1e-9 then
   local tx,ty=q.dx/length,q.dy/length;local nx,ny=ty,-tx
   local axisNormal=horizontal and nx or ny
   local negative,positive=-math.huge,math.huge
   local first,last=1,#textures
   while first<last and textures[first].resourceQuad.empty do first=first+1 end
   while last>first and textures[last].resourceQuad.empty do last=last-1 end
   local a,b=textures[first].resourceQuad,textures[last].resourceQuad
   negative,positive=sectionIntersection(x,y,nx,ny,a.x1-a.nx,a.y1-a.ny,2*a.nx,2*a.ny,negative,positive)
   negative,positive=sectionIntersection(x,y,nx,ny,b.x1+b.dx-b.nx,b.y1+b.dy-b.ny,2*b.nx,2*b.ny,negative,positive)
   local left,right=index,index+1;local takeLeft=true
   -- Search nearest mesh pieces first. Once both edges are found, a piece
   -- outside their projected interval cannot contain a closer intersection.
   while left>=1 or right<=#textures do
    local i
    if left>=1 and(takeLeft or right>#textures)then i=left;left=left-1 else i=right;right=right+1 end
    takeLeft=not takeLeft
    local edge=textures[i].resourceQuad
    local a=horizontal and edge.x1 or edge.y1;local b=a+(horizontal and edge.dx or edge.dy)
    local lo,hi=-math.huge,math.huge
    if negative~=-math.huge and positive~=math.huge then
     lo,hi=at+negative*axisNormal,at+positive*axisNormal
     if lo>hi then lo,hi=hi,lo end
    end
    if b<lo-1e-7 then left=0
    elseif a>hi+1e-7 then right=#textures+1
    elseif not edge.empty then
     negative,positive=sectionIntersection(x,y,nx,ny,edge.x1-edge.nx,edge.y1-edge.ny,edge.dx,edge.dy,negative,positive)
     negative,positive=sectionIntersection(x,y,nx,ny,edge.x1+edge.nx,edge.y1+edge.ny,edge.dx,edge.dy,negative,positive)
    end
   end
   if negative~=-math.huge and positive~=math.huge then
    local mid=(negative+positive)/2;x,y=x+mid*nx,y+mid*ny
   else
    local ax,ay,bx,by=ribbonCrossSection(stroke,f,0)
    if ax then x,y=(ax+bx)/2,(ay+by)/2 end
   end
  end
 else
  local ax,ay,bx,by=ribbonCrossSection(stroke,f,0)
  if ax then x,y=(ax+bx)/2,(ay+by)/2 end
 end
 stroke.sparkBounds,stroke.sparkFraction,stroke.sparkX,stroke.sparkY=stroke.bounds,f,x,y
 return x,y
end
